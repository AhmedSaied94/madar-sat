"""Telegram alerts with a severity each (R17; D7 R9, contracts/bridge-and-alerts.md): logged, never raised.

The alert must never fail a run: a source that is down is exactly when the network or the token may
be wrong too. Without ``TELEGRAM_BOT_TOKEN`` and ``TELEGRAM_CHAT_ID`` the text is logged only, so a
developer's stack runs quiet (R17).

One chat, three severities (FR-040):

- ``critical`` is posted at once, with sound;
- ``warning`` is posted at once with ``disable_notification``;
- ``info`` is appended to the Cairo day's digest in Redis, which ``ops.alert_digest`` posts the next
  morning as one silent message. If Redis fails, the line is posted at once, silently: an alert is
  never dropped.

The "one alert per problem" state stays with each caller (``live_problems``, the ``sources`` health
columns); the severity only says how the text travels. Because that state is written whether or not
the post worked, a post that fails for a passing reason (a timeout, a 429 or a 5xx) is tried again, at
most twice, after :data:`RETRY_DELAYS`; a refusal that won't change (a wrong token or chat) isn't
(spec edge case, B2-R1-1). The morning digest leaves the retry to its task.

Send a test alert of each severity from a worker container (source-alerts.md)::

    python -m app.adapters.alerts test --severity critical|warning|info
"""

from __future__ import annotations

import argparse
import logging
import sys
import time
from collections.abc import Iterator, Sequence
from datetime import UTC, date, datetime
from enum import StrEnum
from functools import lru_cache
from typing import Any, Protocol

import httpx
import redis
from redis.backoff import NoBackoff
from redis.retry import Retry

from app.adapters.config import get_adapter_settings
from app.domain.time import CAIRO

log = logging.getLogger(__name__)

TELEGRAM_HOST = "api.telegram.org"
TIMEOUT_SECONDS = 5.0
# Telegram's limit on one message's text, counted in UTF-16 code units to be safe with emoji.
TELEGRAM_MAX_CHARS = 4096
DIGEST_KEY = "alerts:digest:{day}"
DIGEST_TTL_SECONDS = 72 * 60 * 60
DIGEST_HEADER = "ملخص التنبيهات · {day}"
# An info line must not wait on a Redis that is down: the fallback posts it instead.
REDIS_TIMEOUT_SECONDS = 2.0
TEST_TEXT = "🧪 تنبيه تجريبي من مدار سات · {severity}"
# Seconds before the second and third attempt of a post that failed for a passing reason. With the 5 s
# timeout, a Telegram that hangs costs a caller at most about 19 s, once per problem.
RETRY_DELAYS: tuple[float, ...] = (1.0, 3.0)

_sleep = time.sleep


class Severity(StrEnum):
    CRITICAL = "critical"  # posted at once, with sound
    WARNING = "warning"  # posted at once, disable_notification=True
    INFO = "info"  # appended to the day's digest


class AlertSender(Protocol):
    """``send_alert`` as a caller holds it (``health.record_run``'s ``alert``): the severity is always named."""

    def __call__(self, text: str, *, severity: Severity) -> bool: ...


def now_utc() -> datetime:
    return datetime.now(UTC)


def cairo_day(at: datetime) -> date:
    return at.astimezone(CAIRO).date()


def digest_key(day: date) -> str:
    return DIGEST_KEY.format(day=day.isoformat())


@lru_cache
def digest_store() -> Any:
    """The broker's Redis, unprefixed, failing fast: one attempt of at most 2 s, no retries.

    An info line is sent from inside an ingest transaction or a live poll, so a Redis that is down
    must cost one short attempt before the fallback posts the line. The retry policy is pinned
    rather than left to redis-py's default, which has changed between major versions.
    """
    from app.workers.config import get_worker_settings

    return redis.Redis.from_url(
        get_worker_settings().broker_url,
        socket_timeout=REDIS_TIMEOUT_SECONDS,
        socket_connect_timeout=REDIS_TIMEOUT_SECONDS,
        retry=Retry(NoBackoff(), 0),
    )


def send_alert(text: str, *, severity: Severity, client: httpx.Client | None = None) -> bool:
    """Route ``text`` by its severity; ``True`` when Telegram accepted it or the digest stored it.

    There is no default (research R9): every caller chooses, mypy refuses a call or an
    :class:`AlertSender` alias without one, and a test walks the source tree for calls (T050).
    """
    level = _severity(severity)
    if level is Severity.INFO:
        if _append_to_digest(text):
            return True
        return _deliver(text, silent=True, severity=level, client=client)
    return _deliver(text, silent=level is Severity.WARNING, severity=level, client=client)


def _severity(value: Severity | str) -> Severity:
    try:
        return Severity(value)
    except ValueError:
        log.warning("alert_severity_unknown", extra={"severity": str(value)})
        return Severity.WARNING


def _append_to_digest(text: str) -> bool:
    """``RPUSH`` the line, stamped with Cairo's time, to the Cairo day's list; ``False`` on any failure."""
    at = now_utc()
    key = digest_key(cairo_day(at))
    line = f"{at.astimezone(CAIRO):%H:%M} · {text}"
    try:
        # One transaction, so a line is never both stored and posted by the fallback.
        pipe = digest_store().pipeline(transaction=True)
        pipe.rpush(key, line)
        pipe.expire(key, DIGEST_TTL_SECONDS)
        pipe.execute()
    except Exception as exc:
        log.warning("alert_digest_fallback", extra={"why": type(exc).__name__, "text": text})
        return False
    log.info("alert_queued", extra={"severity": Severity.INFO.value, "text": text})
    return True


def _deliver(
    text: str,
    *,
    silent: bool,
    severity: Severity,
    client: httpx.Client | None = None,
    retries: Sequence[float] = RETRY_DELAYS,
) -> bool:
    """Post ``text`` to the configured chat; every failure is logged as ``alert_not_sent``, never raised.

    A passing failure is tried again after each of ``retries`` seconds, logged as ``alert_retry``.

    The URL is built from :data:`TELEGRAM_HOST`, so no other host can ever be contacted, and the
    token travels in the path of one request that is never logged (constitution V). Only exception
    type names are logged: a message could quote the URL, and the URL holds the token.
    """
    try:
        # Inside the guard: a malformed adapter setting raises a ValidationError here.
        target = get_adapter_settings().telegram_target()
        if target is None:
            log.warning(
                "alert_not_sent", extra={"why": "telegram_not_configured", "severity": severity.value, "text": text}
            )
            return False
        token, chat_id = target
        if client is not None:
            return _post_retrying(client, token, chat_id, text, silent=silent, severity=severity, retries=retries)
        with httpx.Client(timeout=httpx.Timeout(TIMEOUT_SECONDS), follow_redirects=False) as own:
            return _post_retrying(own, token, chat_id, text, silent=silent, severity=severity, retries=retries)
    except Exception as exc:
        # A token with a trailing newline raises ``httpx.InvalidURL``, which is not an ``HTTPError``.
        log.error("alert_not_sent", extra={"why": "error", "error": type(exc).__name__, "severity": severity.value})
        return False


def _post_retrying(
    client: httpx.Client,
    token: str,
    chat_id: str,
    text: str,
    *,
    silent: bool,
    severity: Severity,
    retries: Sequence[float],
) -> bool:
    """One post, then one more after each delay while the failure is a passing one."""
    delays: list[float | None] = [*retries, None]
    for attempt, delay in enumerate(delays, start=1):
        sent, passing, reason = _post(client, token, chat_id, text, silent=silent)
        if sent:
            log.info(
                "alert_sent", extra={"severity": severity.value, "silent": silent, "text": text, "attempts": attempt}
            )
            return True
        if not passing or delay is None:
            log.error("alert_not_sent", extra={**reason, "severity": severity.value, "attempts": attempt})
            return False
        log.warning("alert_retry", extra={**reason, "severity": severity.value, "attempt": attempt, "delay": delay})
        _sleep(delay)
    return False  # pragma: no cover - the last delay is None, so the loop always returns


def _post(
    client: httpx.Client, token: str, chat_id: str, text: str, *, silent: bool
) -> tuple[bool, bool, dict[str, Any]]:
    """``(sent, worth another try, the reason's log fields)``. Only names and statuses: never the URL."""
    url = f"https://{TELEGRAM_HOST}/bot{token}/sendMessage"
    body: dict[str, Any] = {"chat_id": chat_id, "text": text, "disable_web_page_preview": True}
    if silent:
        body["disable_notification"] = True
    try:
        response = client.post(url, json=body)
    except httpx.HTTPError as exc:
        return False, True, {"why": "transport_error", "error": type(exc).__name__}
    if response.status_code >= 400:
        # The response body may echo the request URL; only the status is logged.
        passing = response.status_code == 429 or response.status_code >= 500
        return False, passing, {"why": "rejected", "status": response.status_code}
    return True, False, {}


# --- the morning digest -------------------------------------------------------------------------


def post_digest(store: Any, day: date, *, client: httpx.Client | None = None) -> int:
    """Post one Cairo day's info lines as silent messages; the number of messages sent.

    Each part is trimmed from the list once Telegram has it, so a retry after a refused part posts
    only what is left, and no line twice. A refused part, or Redis failing, raises ``Retryable``
    for the task's base retry; what is left is still there for the next morning's sweep
    (``ops.alert_digest``). An empty day posts nothing.
    """
    from app.workers.base import Retryable

    key = digest_key(day)
    try:
        lines = [_decode(raw) for raw in store.lrange(key, 0, -1)]
    except redis.RedisError as exc:
        raise Retryable(f"digest {day.isoformat()}: {type(exc).__name__}") from exc
    messages = 0
    for text, finished in _parts(DIGEST_HEADER.format(day=day.isoformat()), lines):
        if not _deliver(text, silent=True, severity=Severity.INFO, client=client, retries=()):
            raise Retryable(f"digest {day.isoformat()}: part {messages + 1} was not sent")
        if finished:
            try:
                store.ltrim(key, finished, -1)  # an emptied list is gone, so nothing is left to DEL
            except redis.RedisError as exc:
                raise Retryable(f"digest {day.isoformat()}: {type(exc).__name__} after a part") from exc
        messages += 1
    return messages


def _decode(raw: bytes | str) -> str:
    return raw.decode("utf-8") if isinstance(raw, bytes) else raw


def _units(text: str) -> int:
    return len(text.encode("utf-16-le")) // 2


def _parts(header: str, lines: Sequence[str]) -> Iterator[tuple[str, int]]:
    """``(message, lines finished in it)``: each message is the header, a blank line, then whole lines.

    A line too long for one message is cut into pieces; it counts as finished in the part that holds
    its last piece.
    """
    budget = TELEGRAM_MAX_CHARS - _units(header) - 2
    current: list[str] = []
    used = 0
    finished = 0
    for line in lines:
        pieces = _cut(line, budget)
        for index, piece in enumerate(pieces):
            cost = _units(piece) + (1 if current else 0)
            if current and used + cost > budget:
                yield f"{header}\n\n" + "\n".join(current), finished
                current, used, finished = [], 0, 0
                cost = _units(piece)
            current.append(piece)
            used += cost
            if index == len(pieces) - 1:
                finished += 1
    if current:
        yield f"{header}\n\n" + "\n".join(current), finished


def _cut(line: str, budget: int) -> list[str]:
    """``line`` in pieces of at most ``budget`` UTF-16 units each, never splitting a character."""
    if _units(line) <= budget:
        return [line]
    pieces: list[str] = []
    piece: list[str] = []
    used = 0
    for char in line:
        cost = _units(char)
        if piece and used + cost > budget:
            pieces.append("".join(piece))
            piece, used = [], 0
        piece.append(char)
        used += cost
    if piece:
        pieces.append("".join(piece))
    return pieces


# --- the test command ---------------------------------------------------------------------------


def build_parser() -> argparse.ArgumentParser:
    parser = argparse.ArgumentParser(prog="python -m app.adapters.alerts", description="Send a test alert.")
    commands = parser.add_subparsers(dest="command", required=True)
    test = commands.add_parser("test", help="send one test alert of a severity to the owner's chat")
    test.add_argument("--severity", required=True, choices=[level.value for level in Severity])
    return parser


# The log fields that say why: never the token, which only ever travels in the request's URL.
REASON_FIELDS = ("why", "status", "error")


class _Reasons(logging.Handler):
    """Collects this module's ``alert_not_sent`` and ``alert_digest_fallback`` records for the test command.

    The command runs in its own process (``dc exec``), with no log configuration, so its output is the
    only place the reason can show (B2-R1-3).
    """

    def __init__(self) -> None:
        super().__init__(logging.WARNING)
        self.found: list[tuple[str, str]] = []

    def emit(self, record: logging.LogRecord) -> None:
        event = record.getMessage()
        if event in ("alert_not_sent", "alert_digest_fallback"):
            fields = " ".join(f"{name}={getattr(record, name)}" for name in REASON_FIELDS if hasattr(record, name))
            self.found.append((event, fields))


def main(argv: Sequence[str] | None = None) -> int:
    args = build_parser().parse_args(argv)
    severity = Severity(args.severity)
    reasons = _Reasons()
    log.addHandler(reasons)
    try:
        sent = send_alert(TEST_TEXT.format(severity=severity.value), severity=severity)
    finally:
        log.removeHandler(reasons)
    failures = [fields for event, fields in reasons.found if event == "alert_not_sent"]
    fallback = [fields for event, fields in reasons.found if event == "alert_digest_fallback"]
    if not sent:
        print(f"{severity.value}: not sent: {'; '.join(failures) or 'no reason logged'}")
        return 1
    if severity is Severity.INFO and fallback:
        print(f"info: the digest couldn't store it ({fallback[0]}), so it was posted silently now")
    elif severity is Severity.INFO:
        print("info: stored in today's digest, posted at 05:30 UTC tomorrow")
    else:
        print(f"{severity.value}: sent")
    return 0


if __name__ == "__main__":
    sys.exit(main())
