"""Telegram alerts: one host, a short timeout, a severity each, never raised (T059, R17; D7 T041, R9)."""

from __future__ import annotations

import ast
import json
import logging
import os
from datetime import UTC, date, datetime
from pathlib import Path

import httpx
import pytest
import redis

from app.adapters import alerts
from app.adapters.alerts import Severity
from app.adapters.config import get_adapter_settings

# 23:30 UTC on 2031-01-14 is 01:30 on the 15th in Cairo: the digest is dated by Cairo's day. The year
# keeps these keys apart from any real day's digest on the shared Redis server.
NOW = datetime(2031, 1, 14, 23, 30, tzinfo=UTC)
CAIRO_DAY = "2031-01-15"
DIGEST_KEY = f"alerts:digest:{CAIRO_DAY}"
TEST_REDIS_URL = os.environ.get("TEST_REDIS_URL", "redis://localhost:6380/0")
APP_ROOT = Path(__file__).resolve().parents[2] / "app"


@pytest.fixture(autouse=True)
def _fresh_settings():
    get_adapter_settings.cache_clear()
    yield
    get_adapter_settings.cache_clear()


@pytest.fixture(autouse=True)
def slept(monkeypatch: pytest.MonkeyPatch) -> list[float]:
    """The retry's pauses, recorded instead of slept."""
    delays: list[float] = []
    monkeypatch.setattr(alerts, "_sleep", delays.append)
    return delays


@pytest.fixture
def store():
    """The test Redis, with this file's digest days and the digest lock cleared around each test."""
    client = redis.Redis.from_url(TEST_REDIS_URL)

    def _clear() -> None:
        for key in client.scan_iter(match="alerts:digest:2031-*"):
            client.delete(key)
        client.delete("lock:ops:alert_digest")

    _clear()
    try:
        yield client
    finally:
        _clear()
        client.close()


@pytest.fixture
def configured(monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setenv("TELEGRAM_BOT_TOKEN", "123:abc")
    monkeypatch.setenv("TELEGRAM_CHAT_ID", "-100200")
    get_adapter_settings.cache_clear()


@pytest.fixture
def frozen(monkeypatch: pytest.MonkeyPatch, store) -> None:
    monkeypatch.setattr(alerts, "now_utc", lambda: NOW)
    monkeypatch.setattr(alerts, "digest_store", lambda: store)


class Telegram:
    """A mock transport that records each ``sendMessage`` body."""

    def __init__(self, status: int = 200) -> None:
        self.status = status
        self.bodies: list[dict[str, object]] = []
        self.requests: list[httpx.Request] = []

    def handler(self, request: httpx.Request) -> httpx.Response:
        self.requests.append(request)
        self.bodies.append(json.loads(request.read().decode()))
        return httpx.Response(self.status, json={"ok": self.status < 400})

    def client(self) -> httpx.Client:
        return httpx.Client(transport=httpx.MockTransport(self.handler))

    def install(self, monkeypatch: pytest.MonkeyPatch) -> None:
        """Every client ``alerts`` opens for itself goes to this transport."""
        real_client = httpx.Client
        monkeypatch.setattr(
            alerts.httpx, "Client", lambda **kwargs: real_client(transport=httpx.MockTransport(self.handler))
        )


def _mock(handler) -> httpx.Client:  # noqa: ANN001 - a transport handler
    return httpx.Client(transport=httpx.MockTransport(handler))


# --- the post itself (D3) -----------------------------------------------------------------------


def test_it_posts_to_the_telegram_api_only(configured) -> None:
    telegram = Telegram()

    assert alerts.send_alert("⛔ المصدر ‹ysscores› متوقف", severity=Severity.WARNING, client=telegram.client()) is True

    assert len(telegram.requests) == 1
    request = telegram.requests[0]
    assert request.method == "POST"
    assert request.url.host == "api.telegram.org"
    assert "/bot123:abc/sendMessage" in str(request.url)
    assert telegram.bodies[0]["chat_id"] == "-100200"
    assert "ysscores" in str(telegram.bodies[0]["text"])


def test_it_uses_a_five_second_timeout(monkeypatch: pytest.MonkeyPatch, configured) -> None:
    holder: dict[str, object] = {}
    real_client = httpx.Client

    def factory(**kwargs):  # noqa: ANN001 - the seam
        holder.update(kwargs)
        return real_client(transport=httpx.MockTransport(lambda request: httpx.Response(200)))

    monkeypatch.setattr(alerts.httpx, "Client", factory)
    alerts.send_alert("x", severity=Severity.CRITICAL)

    timeout = holder["timeout"]
    assert isinstance(timeout, httpx.Timeout) and timeout.connect == 5.0


def test_a_transport_error_is_logged_and_swallowed(configured, caplog: pytest.LogCaptureFixture) -> None:
    def handler(request: httpx.Request) -> httpx.Response:
        raise httpx.ConnectError("no route", request=request)

    with caplog.at_level(logging.ERROR):
        sent = alerts.send_alert("x", severity=Severity.CRITICAL, client=_mock(handler))
    assert sent is False
    records = [record for record in caplog.records if record.message == "alert_not_sent"]
    assert records and records[0].why == "transport_error"  # type: ignore[attr-defined]
    assert records[0].severity == "critical"  # type: ignore[attr-defined]


def test_a_rejection_is_logged_without_the_token(configured, caplog: pytest.LogCaptureFixture) -> None:
    telegram = Telegram(status=401)

    with caplog.at_level(logging.ERROR):
        assert alerts.send_alert("x", severity=Severity.WARNING, client=telegram.client()) is False
    records = [record for record in caplog.records if record.message == "alert_not_sent"]
    assert records and records[0].why == "rejected"  # type: ignore[attr-defined]
    assert records[0].status == 401  # type: ignore[attr-defined]
    assert "123:abc" not in caplog.text


class Flaky:
    """Answers each request with the next of ``answers``: a status code, or an exception to raise."""

    def __init__(self, *answers: int | type[httpx.HTTPError]) -> None:
        self.answers = list(answers)
        self.requests = 0

    def handler(self, request: httpx.Request) -> httpx.Response:
        self.requests += 1
        answer = self.answers.pop(0) if len(self.answers) > 1 else self.answers[0]
        if isinstance(answer, int):
            return httpx.Response(answer, json={"ok": answer < 400})
        raise answer("down", request=request)


@pytest.mark.parametrize("severity", [Severity.CRITICAL, Severity.WARNING])
@pytest.mark.parametrize("first", [503, 429, httpx.ConnectTimeout])
def test_a_transient_failure_is_retried_then_sent(
    configured, slept: list[float], caplog: pytest.LogCaptureFixture, severity: Severity, first: object
) -> None:
    """B2-R1-1: the spec's edge case, "logged with the failure and retried"."""
    telegram = Flaky(first, 200)  # type: ignore[arg-type]

    with caplog.at_level(logging.INFO):
        assert alerts.send_alert("x", severity=severity, client=_mock(telegram.handler)) is True

    assert telegram.requests == 2
    assert slept == [alerts.RETRY_DELAYS[0]]
    retries = [record for record in caplog.records if record.message == "alert_retry"]
    assert len(retries) == 1 and retries[0].attempt == 1  # type: ignore[attr-defined]
    assert not [record for record in caplog.records if record.message == "alert_not_sent"]


def test_the_retry_is_bounded_and_the_last_failure_logged(
    configured, slept: list[float], caplog: pytest.LogCaptureFixture
) -> None:
    telegram = Flaky(httpx.ConnectTimeout)

    with caplog.at_level(logging.INFO):
        assert alerts.send_alert("x", severity=Severity.CRITICAL, client=_mock(telegram.handler)) is False

    assert telegram.requests == len(alerts.RETRY_DELAYS) + 1
    assert slept == list(alerts.RETRY_DELAYS)
    [failed] = [record for record in caplog.records if record.message == "alert_not_sent"]
    assert (failed.why, failed.attempts) == ("transport_error", len(alerts.RETRY_DELAYS) + 1)  # type: ignore[attr-defined]


@pytest.mark.parametrize("status", [400, 401, 403, 404])
def test_a_refusal_that_wont_change_is_not_retried(configured, slept: list[float], status: int) -> None:
    telegram = Flaky(status)

    assert alerts.send_alert("x", severity=Severity.CRITICAL, client=_mock(telegram.handler)) is False

    assert telegram.requests == 1
    assert slept == []


def test_the_digest_post_leaves_the_retry_to_its_task(configured, slept: list[float], store) -> None:
    """``ops.alert_digest`` retries itself (``Retryable``), so a digest part makes one attempt."""
    from app.workers.base import Retryable

    telegram = Flaky(503)
    _seed(store, "2031-01-14", ["07:10 · سطر"])

    with pytest.raises(Retryable):
        alerts.post_digest(store, date(2031, 1, 14), client=_mock(telegram.handler))

    assert telegram.requests == 1
    assert slept == []


def test_without_settings_it_only_logs(monkeypatch: pytest.MonkeyPatch, caplog: pytest.LogCaptureFixture) -> None:
    monkeypatch.delenv("TELEGRAM_BOT_TOKEN", raising=False)
    monkeypatch.delenv("TELEGRAM_CHAT_ID", raising=False)
    get_adapter_settings.cache_clear()

    def handler(request: httpx.Request) -> httpx.Response:  # pragma: no cover - never called
        raise AssertionError("no request may leave without a token")

    with caplog.at_level(logging.WARNING):
        assert alerts.send_alert("⛔ يعمل", severity=Severity.CRITICAL, client=_mock(handler)) is False
    records = [record for record in caplog.records if record.message == "alert_not_sent"]
    assert records and records[0].why == "telegram_not_configured"  # type: ignore[attr-defined]


# --- severities (D7 R9) -------------------------------------------------------------------------


def test_a_critical_alert_posts_with_sound(configured) -> None:
    telegram = Telegram()

    assert alerts.send_alert("كل المصادر متوقفة", severity=Severity.CRITICAL, client=telegram.client()) is True

    assert len(telegram.bodies) == 1
    assert telegram.bodies[0].get("disable_notification", False) is False


def test_a_warning_posts_silently(configured) -> None:
    telegram = Telegram()

    assert alerts.send_alert("المصدر ‹yallakora› متوقف", severity=Severity.WARNING, client=telegram.client()) is True

    assert telegram.bodies[0]["disable_notification"] is True


def test_every_caller_must_choose_a_severity() -> None:
    """B2-R1-5, research R9: no default, so mypy refuses a call or an alias that leaves it out."""
    import inspect

    from app.adapters import health

    parameter = inspect.signature(alerts.send_alert).parameters["severity"]
    assert parameter.kind is inspect.Parameter.KEYWORD_ONLY
    assert parameter.default is inspect.Parameter.empty
    assert inspect.signature(alerts.AlertSender.__call__).parameters["severity"].default is inspect.Parameter.empty
    assert "AlertSender" in str(inspect.signature(health.record_run).parameters["alert"].annotation)


def test_a_severity_given_as_text_is_accepted(configured) -> None:
    telegram = Telegram()

    assert alerts.send_alert("x", severity="critical", client=telegram.client()) is True  # type: ignore[arg-type]

    assert telegram.bodies[0].get("disable_notification", False) is False


def test_an_info_line_goes_to_the_cairo_days_digest_and_is_not_posted(configured, frozen, store) -> None:
    telegram = Telegram()

    assert alerts.send_alert("عاد المصدر ‹ysscores› للعمل.", severity=Severity.INFO, client=telegram.client()) is True

    assert telegram.bodies == []
    lines = [line.decode() for line in store.lrange(DIGEST_KEY, 0, -1)]
    assert lines == ["01:30 · عاد المصدر ‹ysscores› للعمل."]
    ttl = store.ttl(DIGEST_KEY)
    assert 71 * 3600 < ttl <= 72 * 3600


def test_info_lines_keep_their_order(configured, frozen, store) -> None:
    for text in ("الأول", "الثاني", "الثالث"):
        alerts.send_alert(text, severity=Severity.INFO)

    stored = [line.decode().split(" · ", 1)[1] for line in store.lrange(DIGEST_KEY, 0, -1)]
    assert stored == ["الأول", "الثاني", "الثالث"]


def test_an_info_line_is_stored_even_without_telegram(monkeypatch: pytest.MonkeyPatch, frozen, store) -> None:
    """The digest posts later; a developer's stack still keeps the line for the day."""
    monkeypatch.delenv("TELEGRAM_BOT_TOKEN", raising=False)
    get_adapter_settings.cache_clear()

    assert alerts.send_alert("x", severity=Severity.INFO) is True
    assert store.llen(DIGEST_KEY) == 1


class BrokenRedis:
    """Redis refusing the connection: the pipeline queues, and ``execute`` fails."""

    def pipeline(self, transaction: bool = True) -> BrokenRedis:
        assert transaction is True  # the push and its expiry go together or not at all
        return self

    def rpush(self, *args: object) -> BrokenRedis:
        return self

    def expire(self, *args: object) -> BrokenRedis:
        return self

    def execute(self) -> list[object]:
        raise redis.exceptions.ConnectionError("Error 111 connecting to redis:6379. Connection refused.")


def test_redis_down_on_info_posts_at_once_silently(
    monkeypatch: pytest.MonkeyPatch, configured, caplog: pytest.LogCaptureFixture
) -> None:
    """An alert is never dropped: the line goes out now, without sound (R9)."""
    monkeypatch.setattr(alerts, "now_utc", lambda: NOW)
    monkeypatch.setattr(alerts, "digest_store", BrokenRedis)
    telegram = Telegram()

    with caplog.at_level(logging.WARNING):
        sent = alerts.send_alert("عاد المصدر ‹ysscores› للعمل.", severity=Severity.INFO, client=telegram.client())

    assert sent is True
    assert len(telegram.bodies) == 1
    assert telegram.bodies[0]["disable_notification"] is True
    assert "عاد المصدر" in str(telegram.bodies[0]["text"])
    assert any(record.message == "alert_digest_fallback" for record in caplog.records)


def test_a_store_that_cannot_be_built_also_falls_back(monkeypatch: pytest.MonkeyPatch, configured) -> None:
    """No broker URL at all is the same as Redis down: the line still goes out."""

    def no_store() -> object:
        raise RuntimeError("the worker app needs CELERY_BROKER_URL (or REDIS_URL) to find its broker")

    monkeypatch.setattr(alerts, "digest_store", no_store)
    telegram = Telegram()

    assert alerts.send_alert("x", severity=Severity.INFO, client=telegram.client()) is True
    assert telegram.bodies[0]["disable_notification"] is True


def test_a_token_with_a_trailing_newline_returns_false_and_never_raises(
    monkeypatch: pytest.MonkeyPatch, caplog: pytest.LogCaptureFixture
) -> None:
    """The open D6 finding: ``httpx.InvalidURL`` is not an ``HTTPError``, and it escaped (FR-041)."""
    monkeypatch.setenv("TELEGRAM_BOT_TOKEN", "123:abc\n")
    monkeypatch.setenv("TELEGRAM_CHAT_ID", "42")
    get_adapter_settings.cache_clear()

    with caplog.at_level(logging.WARNING):
        sent = alerts.send_alert("x", severity=Severity.CRITICAL, client=Telegram().client())

    assert sent is False
    records = [record for record in caplog.records if record.message == "alert_not_sent"]
    assert records and records[0].severity == "critical"  # type: ignore[attr-defined]
    assert records[0].error == "InvalidURL"  # type: ignore[attr-defined]
    assert "123:abc" not in caplog.text


def test_the_digest_store_fails_fast(monkeypatch: pytest.MonkeyPatch, configured) -> None:
    """One attempt of at most 2 s and no retries, so a dead Redis costs the caller little."""
    from redis.backoff import NoBackoff

    from app.workers.config import get_worker_settings

    monkeypatch.setenv("CELERY_BROKER_URL", "redis://127.0.0.1:1/0")  # nothing listens on port 1
    get_worker_settings.cache_clear()
    alerts.digest_store.cache_clear()
    telegram = Telegram()
    try:
        store = alerts.digest_store()
        sent = alerts.send_alert("x", severity=Severity.INFO, client=telegram.client())
    finally:
        get_worker_settings.cache_clear()
        alerts.digest_store.cache_clear()

    retry = store.get_retry()
    assert retry is not None and retry._retries == 0 and isinstance(retry._backoff, NoBackoff)
    options = store.connection_pool.connection_kwargs
    assert options["socket_timeout"] == options["socket_connect_timeout"] == 2.0
    assert sent is True
    assert telegram.bodies[0]["disable_notification"] is True


def test_a_broken_setting_is_logged_and_never_raised(
    monkeypatch: pytest.MonkeyPatch, caplog: pytest.LogCaptureFixture
) -> None:
    """A malformed adapter variable makes the settings raise; the live poller must not see it."""

    def broken() -> object:
        raise ValueError("SOURCE_BREAKER_THRESHOLD: Input should be a valid integer")

    monkeypatch.setattr(alerts, "get_adapter_settings", broken)

    with caplog.at_level(logging.ERROR):
        assert alerts.send_alert("x", severity=Severity.CRITICAL) is False
    records = [record for record in caplog.records if record.message == "alert_not_sent"]
    assert records and records[0].why == "error"  # type: ignore[attr-defined]


# --- the morning digest -------------------------------------------------------------------------


def _seed(store: redis.Redis, day: str, lines: list[str]) -> None:
    for line in lines:
        store.rpush(f"alerts:digest:{day}", line)
    store.expire(f"alerts:digest:{day}", 72 * 3600)


def test_the_digest_posts_one_silent_message_and_clears_the_day(
    monkeypatch: pytest.MonkeyPatch, configured, frozen, store
) -> None:
    from app.adapters import tasks

    monkeypatch.setattr(tasks, "redis_client", lambda: store)
    telegram = Telegram()
    telegram.install(monkeypatch)
    # NOW is 01:30 on the 15th in Cairo, so yesterday is the 14th.
    _seed(store, "2031-01-14", ["07:10 · عاد المصدر ‹ysscores› للعمل.", "21:30 · تقرير الجسر 2031-01-14: نظيف"])

    result = tasks.alert_digest.apply().get()

    assert result == {"day": "2031-01-14", "lines": 2, "messages": 1}
    assert len(telegram.bodies) == 1
    body = telegram.bodies[0]
    assert body["disable_notification"] is True
    text = str(body["text"])
    assert text.startswith("ملخص التنبيهات · 2031-01-14")
    assert "عاد المصدر ‹ysscores› للعمل." in text and "تقرير الجسر" in text
    assert text.index("عاد المصدر") < text.index("تقرير الجسر")
    assert store.exists("alerts:digest:2031-01-14") == 0


def test_an_empty_day_posts_nothing(monkeypatch: pytest.MonkeyPatch, configured, frozen, store) -> None:
    from app.adapters import tasks

    monkeypatch.setattr(tasks, "redis_client", lambda: store)
    telegram = Telegram()
    telegram.install(monkeypatch)

    assert tasks.alert_digest.apply().get() == {"day": "2031-01-14", "lines": 0, "messages": 0}
    assert telegram.bodies == []


def test_a_long_digest_is_split_under_telegrams_limit(
    monkeypatch: pytest.MonkeyPatch, configured, frozen, store
) -> None:
    from app.adapters import tasks

    monkeypatch.setattr(tasks, "redis_client", lambda: store)
    telegram = Telegram()
    telegram.install(monkeypatch)
    lines = [f"{index:02d}:00 · " + "عاد المصدر ‹livesoccertv› للعمل بعد انقطاع طويل. " * 6 for index in range(60)]
    _seed(store, "2031-01-14", lines)

    result = tasks.alert_digest.apply().get()

    assert result["lines"] == 60
    assert result["messages"] == len(telegram.bodies) > 1
    texts = [str(body["text"]) for body in telegram.bodies]
    for text in texts:
        assert len(text.encode("utf-16-le")) // 2 <= 4096
        assert text.startswith("ملخص التنبيهات · 2031-01-14")
    joined = "\n".join(texts)
    assert all(line in joined for line in lines)  # nothing lost, nothing cut in half
    assert store.exists("alerts:digest:2031-01-14") == 0


def test_a_failed_post_keeps_the_rest_for_the_retry(monkeypatch: pytest.MonkeyPatch, configured, store) -> None:
    """A part that went out is trimmed; the rest waits, so a retry never posts a line twice."""
    from app.workers.base import Retryable

    sent: list[str] = []

    def deliver(text: str, *, silent: bool, severity: Severity, client: object = None, **_: object) -> bool:
        if sent:
            return False  # the second part fails
        sent.append(text)
        return True

    monkeypatch.setattr(alerts, "_deliver", deliver)
    lines = [f"{index:02d}:00 · " + "سطر طويل في الملخص. " * 30 for index in range(20)]
    _seed(store, "2031-01-14", lines)

    with pytest.raises(Retryable):
        alerts.post_digest(store, date(2031, 1, 14))

    remaining = [line.decode() for line in store.lrange("alerts:digest:2031-01-14", 0, -1)]
    posted = len(lines) - len(remaining)
    assert remaining and posted > 0
    assert remaining == lines[posted:]
    assert all(line in sent[0] for line in lines[:posted])
    assert all(line not in sent[0] for line in remaining)


def test_a_line_longer_than_a_message_is_cut_not_dropped(monkeypatch: pytest.MonkeyPatch, configured, store) -> None:
    telegram = Telegram()
    telegram.install(monkeypatch)
    _seed(store, "2031-01-14", ["07:10 · " + "ا" * 9000])

    assert alerts.post_digest(store, date(2031, 1, 14)) == 3
    texts = [str(body["text"]) for body in telegram.bodies]
    assert all(len(text.encode("utf-16-le")) // 2 <= 4096 for text in texts)
    bodies = [text.split("\n\n", 1)[1] for text in texts]  # the header has alefs of its own
    assert sum(body.count("ا") for body in bodies) == 9000


def test_redis_failing_after_a_part_raises_retryable(monkeypatch: pytest.MonkeyPatch, configured, store) -> None:
    from app.workers.base import Retryable

    telegram = Telegram()
    telegram.install(monkeypatch)
    _seed(store, "2031-01-14", ["07:10 · x"])

    class TrimFails:
        def lrange(self, *args: object) -> list[bytes]:
            return store.lrange(*args)

        def ltrim(self, *args: object) -> bool:
            raise redis.exceptions.ConnectionError("gone")

    with pytest.raises(Retryable):
        alerts.post_digest(TrimFails(), date(2031, 1, 14))
    assert len(telegram.bodies) == 1


def test_a_day_a_failed_morning_left_is_posted_the_next_morning(
    monkeypatch: pytest.MonkeyPatch, configured, frozen, store
) -> None:
    """The base retry is half a minute; the sweep is what keeps an outage at 05:30 from losing a day."""
    from app.adapters import tasks

    monkeypatch.setattr(tasks, "redis_client", lambda: store)
    telegram = Telegram()
    telegram.install(monkeypatch)
    _seed(store, "2031-01-13", ["06:00 · من يوم سابق"])
    _seed(store, "2031-01-14", ["07:10 · من الأمس"])
    _seed(store, "2031-01-11", ["05:00 · منتهي"])  # past the 72 h the lines are kept: not swept

    result = tasks.alert_digest.apply().get()

    assert result == {"day": "2031-01-14", "lines": 2, "messages": 2, "earlier": ["2031-01-13"]}
    texts = [str(body["text"]) for body in telegram.bodies]
    assert texts[0].startswith("ملخص التنبيهات · 2031-01-13") and "من يوم سابق" in texts[0]
    assert texts[1].startswith("ملخص التنبيهات · 2031-01-14") and "من الأمس" in texts[1]
    assert store.exists("alerts:digest:2031-01-13") == 0
    assert store.exists("alerts:digest:2031-01-14") == 0


def test_a_day_given_by_hand_posts_only_that_day(monkeypatch: pytest.MonkeyPatch, configured, frozen, store) -> None:
    from app.adapters import tasks

    monkeypatch.setattr(tasks, "redis_client", lambda: store)
    telegram = Telegram()
    telegram.install(monkeypatch)
    _seed(store, "2031-01-15", ["00:10 · اليوم"])
    _seed(store, "2031-01-14", ["07:10 · من الأمس"])

    assert tasks.alert_digest.apply(kwargs={"day": "2031-01-15"}).get() == {
        "day": "2031-01-15",
        "lines": 1,
        "messages": 1,
    }
    assert store.llen("alerts:digest:2031-01-14") == 1


def test_without_telegram_the_digest_keeps_the_day(monkeypatch: pytest.MonkeyPatch, frozen, store) -> None:
    from app.adapters import tasks

    monkeypatch.delenv("TELEGRAM_BOT_TOKEN", raising=False)
    get_adapter_settings.cache_clear()
    monkeypatch.setattr(tasks, "redis_client", lambda: store)
    _seed(store, "2031-01-14", ["07:10 · x"])

    assert tasks.alert_digest.apply().get() == {"day": "2031-01-14", "lines": 1, "messages": 0, "skipped": True}
    assert store.llen("alerts:digest:2031-01-14") == 1


def test_the_digest_holds_its_lock(monkeypatch: pytest.MonkeyPatch, configured, frozen, store) -> None:
    from app.adapters import tasks

    monkeypatch.setattr(tasks, "redis_client", lambda: store)
    telegram = Telegram()
    telegram.install(monkeypatch)
    _seed(store, "2031-01-14", ["07:10 · x"])
    store.set("lock:ops:alert_digest", "someone-else", ex=60)

    assert tasks.alert_digest.apply().get() == {"skipped": True, "why": "lock_held"}
    assert telegram.bodies == []
    assert store.llen("alerts:digest:2031-01-14") == 1


def test_the_digest_runs_at_0530_utc_on_maintenance() -> None:
    from app.adapters.schedule import BEAT_SCHEDULE
    from app.adapters.tasks import IngestionRouter

    entry = BEAT_SCHEDULE["alert-digest"]
    assert entry["task"] == "ops.alert_digest"
    assert entry["options"] == {"queue": "maintenance"}
    assert str(entry["schedule"]) == "<crontab: 30 5 * * * (m/h/dM/MY/d)>"
    assert IngestionRouter().route_for_task("ops.alert_digest") == {"queue": "maintenance"}


def test_the_digest_task_is_bound_with_the_base_retry() -> None:
    from app.adapters.tasks import alert_digest
    from app.workers.base import BaseTask, Retryable

    assert isinstance(alert_digest, BaseTask)
    assert Retryable in alert_digest.autoretry_for


# --- the test command (source-alerts.md) ----------------------------------------------------------


@pytest.mark.parametrize(("severity", "silent"), [("critical", False), ("warning", True)])
def test_the_test_command_posts_one_alert_of_the_severity(
    monkeypatch: pytest.MonkeyPatch, configured, severity: str, silent: bool, capsys: pytest.CaptureFixture[str]
) -> None:
    telegram = Telegram()
    telegram.install(monkeypatch)

    assert alerts.main(["test", "--severity", severity]) == 0

    assert len(telegram.bodies) == 1
    assert bool(telegram.bodies[0].get("disable_notification", False)) is silent
    assert severity in str(telegram.bodies[0]["text"])
    assert "sent" in capsys.readouterr().out


def test_the_test_command_puts_an_info_line_in_the_digest(
    monkeypatch: pytest.MonkeyPatch, configured, frozen, store, capsys: pytest.CaptureFixture[str]
) -> None:
    telegram = Telegram()
    telegram.install(monkeypatch)

    assert alerts.main(["test", "--severity", "info"]) == 0

    assert telegram.bodies == []
    assert store.llen(DIGEST_KEY) == 1
    assert "digest" in capsys.readouterr().out


def test_the_test_command_exits_one_when_nothing_was_sent(
    monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str]
) -> None:
    monkeypatch.delenv("TELEGRAM_BOT_TOKEN", raising=False)
    get_adapter_settings.cache_clear()

    assert alerts.main(["test", "--severity", "critical"]) == 1
    assert "not sent" in capsys.readouterr().out


@pytest.mark.parametrize(("token", "reason"), [(None, "telegram_not_configured"), ("123:abc\n", "InvalidURL")])
def test_the_test_command_prints_why_nothing_was_sent(
    monkeypatch: pytest.MonkeyPatch, capsys: pytest.CaptureFixture[str], token: str | None, reason: str
) -> None:
    """B2-R1-3: the command runs in its own process, so its own output must say why, without the token."""
    if token is None:
        monkeypatch.delenv("TELEGRAM_BOT_TOKEN", raising=False)
    else:
        monkeypatch.setenv("TELEGRAM_BOT_TOKEN", token)
        monkeypatch.setenv("TELEGRAM_CHAT_ID", "42")
    get_adapter_settings.cache_clear()

    assert alerts.main(["test", "--severity", "critical"]) == 1

    out = capsys.readouterr().out
    assert "critical: not sent" in out and reason in out
    assert "123:abc" not in out


def test_the_test_command_prints_telegrams_refusal(
    monkeypatch: pytest.MonkeyPatch, configured, capsys: pytest.CaptureFixture[str]
) -> None:
    Telegram(status=403).install(monkeypatch)

    assert alerts.main(["test", "--severity", "warning"]) == 1

    out = capsys.readouterr().out
    assert "warning: not sent" in out and "rejected" in out and "403" in out


def test_the_test_command_says_when_an_info_line_was_posted_instead(
    monkeypatch: pytest.MonkeyPatch, configured, capsys: pytest.CaptureFixture[str]
) -> None:
    telegram = Telegram()
    telegram.install(monkeypatch)

    def broken() -> object:
        raise redis.ConnectionError("down")

    monkeypatch.setattr(alerts, "digest_store", broken)

    assert alerts.main(["test", "--severity", "info"]) == 0

    out = capsys.readouterr().out
    assert len(telegram.bodies) == 1 and telegram.bodies[0]["disable_notification"] is True
    assert "posted silently now" in out and "ConnectionError" in out


def test_the_test_command_refuses_an_unknown_severity() -> None:
    with pytest.raises(SystemExit) as exc:
        alerts.main(["test", "--severity", "loud"])
    assert exc.value.code == 2


# --- every caller names its severity (T050) -------------------------------------------------------


def _calls_without_severity(root: Path) -> list[str]:
    """``path:line`` of every ``send_alert(...)`` call under ``root`` that has no ``severity=``."""
    missing = []
    for path in sorted(root.rglob("*.py")):
        tree = ast.parse(path.read_text(encoding="utf-8"), filename=str(path))
        for node in ast.walk(tree):
            if not isinstance(node, ast.Call):
                continue
            func = node.func
            name = func.id if isinstance(func, ast.Name) else func.attr if isinstance(func, ast.Attribute) else None
            if name == "send_alert" and not any(keyword.arg == "severity" for keyword in node.keywords):
                missing.append(f"{path.relative_to(root.parent).as_posix()}:{node.lineno}")
    return missing


def test_the_walk_finds_a_call_without_severity(tmp_path: Path) -> None:
    """The walk itself works, so the test below means something."""
    package = tmp_path / "app"
    package.mkdir()
    (package / "a.py").write_text(
        "from app.adapters.alerts import send_alert, Severity\n"
        "send_alert('x')\n"
        "send_alert('y', severity=Severity.INFO)\n"
        "import app.adapters.alerts as alerts\n"
        "alerts.send_alert('z')\n",
        encoding="utf-8",
    )

    assert _calls_without_severity(package) == ["app/a.py:2", "app/a.py:5"]


def test_every_send_alert_call_names_its_severity() -> None:
    """Every caller chooses: the WARNING default only bridged B1's callers until T030 (T050, research R9)."""
    assert _calls_without_severity(APP_ROOT) == []
