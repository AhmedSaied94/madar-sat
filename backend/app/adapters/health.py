"""Source health: the circuit breaker, the zero-items alarm and the ``sources`` bump (R17).

Called once per run, inside the ingest transaction that writes ``import_runs``, so the run row and
the breaker can never disagree. Revision ``0005`` (Lane B1) adds the four columns; this module names
them in SQL rather than adding them to ``app.db.models``, which Lane B1 owns.

Alerts go through :func:`app.adapters.alerts.send_alert`: logged and swallowed, never raised. Each
names its severity (D7 R9): an opened breaker and a zero-items run are warnings, the run that brings
items again after either is an info line for the morning digest, and every fixture source stopped at
once is the one critical alert this module raises.
"""

from __future__ import annotations

from collections.abc import Callable
from dataclasses import dataclass
from datetime import UTC, date, datetime, timedelta
from typing import Any

from sqlalchemy import func, text, update

from app.adapters.alerts import Severity, send_alert
from app.domain.time import CAIRO

# The four columns ``0005`` adds to ``sources`` (data-model §Source health).
HEALTH_COLUMNS_SQL = """
SELECT consecutive_failures, breaker_opened_at, last_success_at, last_zero_alert_on
FROM sources WHERE name = :name
"""
# The breaker's dead-man switch: when it opened, and for how many failures.
OPEN_BREAKER_SQL = """
UPDATE sources
   SET consecutive_failures = consecutive_failures + 1,
       breaker_opened_at = CASE
           WHEN consecutive_failures + 1 >= :threshold AND breaker_opened_at IS NULL THEN :now
           ELSE breaker_opened_at END,
       updated_at = now()
 WHERE name = :name
RETURNING consecutive_failures, breaker_opened_at
"""
# A zero-items run counts as a failure, but alerts at most once per source per Cairo day.
ZERO_ALERT_SQL = """
UPDATE sources SET last_zero_alert_on = :today, updated_at = now()
 WHERE name = :name
   AND (last_zero_alert_on IS NULL OR last_zero_alert_on <> :today)
RETURNING last_zero_alert_on
"""
SUCCESS_SQL = """
UPDATE sources
   SET consecutive_failures = 0,
       last_success_at = :finished_at,
       updated_at = now()
 WHERE name = :name
RETURNING last_success_at
"""
LIVE_POLLER = "live_poller"
LIVE_FAILURE_SQL = """
UPDATE sources SET consecutive_failures = consecutive_failures + 1, updated_at = now()
 WHERE name = 'live_poller'
"""
# sporteventz lists about 40 events in two weeks, so a valid empty response is normal there and
# only alarms after a week with no records at all (D6 R21, FR-039).
ZERO_ITEMS_GRACE_DAYS: dict[str, int] = {"sporteventz": 7}
GRACE_BASELINE_SQL = """
SELECT max(finished_at) FILTER (WHERE items_found > 0), min(started_at)
  FROM import_runs WHERE source = :source
"""

# D7 R9: the run that brings items again reports a recovery, but only after an alert was sent. A
# resume (Lane B1) clears the breaker and the count, so the runs' own logs (``_compact_log``'s
# ``health``) are what remember the alert. ``finished_at``, because a run fetched before the last
# success can still be ingested after it.
ALERTED_SINCE_SQL = """
SELECT EXISTS (
    SELECT 1 FROM import_runs
     WHERE source = :source
       AND finished_at > coalesce(CAST(:since AS timestamptz), '-infinity'::timestamptz)
       AND (log -> 'health' ->> 'breaker_opened' = 'true' OR log -> 'health' ->> 'zero_items_alert' = 'true')
)
"""
RECOVERED_TEXT = "✅ المصدر ‹{source}› جلب عناصر من جديد."
RECOVERED_BREAKER_OPEN_TEXT = "✅ المصدر ‹{source}› جلب عناصر من جديد، والقاطع ما زال مفتوحًا حتى الاستئناف."

# Every football fixture source stopped at once (contracts/bridge-and-alerts.md): one critical alert,
# kept once in ``live_problems`` under ``fixtures_down``, closed by the first run with items from any of
# them once not all three breakers are open (a resume alone proves nothing).
FIXTURE_SOURCES = ("ysscores", "livesoccertv", "yallakora")
FIXTURES_DOWN_KEY = "fixtures_down"
FIXTURES_DOWN_TEXT = (
    "⛔ كل مصادر المباريات متوقفة (ysscores وlivesoccertv وyallakora): لن تصل مباريات ولا قنوات جديدة حتى يعود أحدها."
)
FIXTURES_BACK_TEXT = "✅ عاد مصدر واحد على الأقل من مصادر المباريات للعمل."
OPEN_FIXTURE_BREAKERS_SQL = """
SELECT count(*) FROM sources WHERE name = ANY(:names) AND breaker_opened_at IS NOT NULL
"""
OPEN_PROBLEM_SQL = """
INSERT INTO live_problems AS problem (key, opened_at, alerted_at) VALUES (:key, :now, :now)
ON CONFLICT (key) DO UPDATE
   SET opened_at = :now, closed_at = NULL, raw_ref = NULL, alerted_at = :now, recovered_alerted_at = NULL
 WHERE problem.closed_at IS NOT NULL
RETURNING key
"""
CLOSE_PROBLEM_SQL = """
UPDATE live_problems SET closed_at = :now, recovered_alerted_at = :now
 WHERE key = :key AND closed_at IS NULL
RETURNING key
"""


@dataclass(frozen=True, slots=True)
class HealthOutcome:
    """What the run did to the source row, for the compact run log (A13)."""

    consecutive_failures: int = 0
    breaker_opened: bool = False
    zero_alert_sent: bool = False

    def as_log(self) -> dict[str, Any]:
        return {
            "consecutive_failures": self.consecutive_failures,
            "breaker_opened": self.breaker_opened,
            "zero_items_alert": self.zero_alert_sent,
        }


def bump_datasets(session: Any, names: list[str]) -> None:
    """The sync twin of Lane B1's ``app.services.admin.writer.bump_datasets``.

    Same rows, same statement shape: ``version = version + 1`` for each name. Called as the last
    write of the ingest transaction, so an ``ETag`` built from the version changes after the run
    (R12, R17).
    """
    from app.db.models import DatasetVersion

    wanted = sorted(set(names))
    if not wanted:
        return
    session.flush()
    session.execute(
        update(DatasetVersion)
        .where(DatasetVersion.name.in_(wanted))
        .values(version=DatasetVersion.version + 1, updated_at=func.now())
    )


def cairo_today(now: datetime) -> date:
    return now.astimezone(CAIRO).date()


def record_run(
    session: Any,
    *,
    source: str,
    status: str,
    items_found: int,
    finished_at: datetime,
    pages: int = 0,
    targets: int = 0,
    alert: Any = None,
    now: datetime | None = None,
    bump: bool = True,
) -> HealthOutcome:
    """Update the source row for one finished run, then bump ``sources`` in the same transaction.

    - ``failed``: ``consecutive_failures + 1``; at the threshold the breaker opens and one warning
      goes out ("⛔ المصدر ‹name› متوقف بعد ‹N› محاولات فاشلة");
    - zero items with pages or targets: the same count, plus one warning per Cairo day;
    - ``succeeded``/``partial`` with items: the count resets and ``last_success_at`` moves, with an
      info line when either warning went out since the last success;
    - for a fixture source, every fixture source's breaker open is one critical alert, and the first
      run with items from any of them afterwards is its info recovery.
    """
    from app.adapters.config import get_adapter_settings

    settings = get_adapter_settings()
    when = now or datetime.now(UTC)
    notify: Callable[..., bool] = send_alert if alert is None else alert
    outcome = HealthOutcome()

    zero_items = status != "failed" and items_found == 0 and (pages > 0 or targets > 0)
    if zero_items and source in ZERO_ITEMS_GRACE_DAYS:
        zero_items = not _within_zero_grace(session, source, when, ZERO_ITEMS_GRACE_DAYS[source])
    failure = status == "failed" or zero_items

    if status == "stopped":
        # A run that stopped on purpose (no key, an exhausted budget) is neither a failure nor a
        # quiet source: it touches neither the breaker nor the zero-items alarm (FR-035).
        if bump:
            bump_datasets(session, ["sources"])
        return outcome

    if failure:
        before = session.execute(text(HEALTH_COLUMNS_SQL), {"name": source}).first()
        opened_before = bool(before is not None and before[1] is not None)
        failures_before = int(before[0]) if before is not None else 0
        row = session.execute(
            text(OPEN_BREAKER_SQL),
            {"name": source, "threshold": settings.source_breaker_threshold, "now": when},
        ).first()
        failures = int(row[0]) if row is not None else failures_before + 1
        breaker_opened = (not opened_before) and row is not None and row[1] is not None
        if breaker_opened:
            notify(f"⛔ المصدر ‹{source}› متوقف بعد ‹{failures}› محاولات فاشلة", severity=Severity.WARNING)
        zero_sent = False
        if zero_items:
            zero_row = session.execute(text(ZERO_ALERT_SQL), {"name": source, "today": cairo_today(when)}).first()
            zero_sent = zero_row is not None
            if zero_sent:
                notify(f"⚠️ المصدر ‹{source}› لم يجد أي عناصر", severity=Severity.WARNING)
        outcome = HealthOutcome(consecutive_failures=failures, breaker_opened=breaker_opened, zero_alert_sent=zero_sent)
    elif items_found > 0:
        recovery = _recovery_text(session, source)
        session.execute(text(SUCCESS_SQL), {"name": source, "finished_at": finished_at})
        if recovery is not None:
            notify(recovery, severity=Severity.INFO)

    if source in FIXTURE_SOURCES:
        _check_fixtures_down(session, when, notify, brought_items=not failure and items_found > 0)
    if bump:
        bump_datasets(session, ["sources"])
    return outcome


def _recovery_text(session: Any, source: str) -> str | None:
    """The info line for a run with items, when a breaker or zero-items warning went out since the last one."""
    before = session.execute(text(HEALTH_COLUMNS_SQL), {"name": source}).first()
    if before is None:
        return None
    _, breaker_opened_at, last_success_at, _ = before
    alerted = session.execute(text(ALERTED_SINCE_SQL), {"source": source, "since": last_success_at}).scalar_one()
    if not alerted:
        return None
    template = RECOVERED_TEXT if breaker_opened_at is None else RECOVERED_BREAKER_OPEN_TEXT
    return template.format(source=source)


def _check_fixtures_down(session: Any, now: datetime, notify: Callable[..., bool], *, brought_items: bool) -> None:
    """Open ``fixtures_down`` when every fixture source's breaker is open; close it on a run with items.

    The ``live_problems`` row is the "one alert per problem" state (contracts/bridge-and-alerts.md):
    the insert or the reopen returns a row only the first time, and so does the close. A resume
    clears a breaker without proving the source works, so only a run that brought items closes it.
    The advisory lock makes two sources' ingests count the breakers one after the other, so two
    breakers opening in overlapping transactions can't both count two and stay silent.
    """
    session.execute(text("SELECT pg_advisory_xact_lock(hashtext(:key))"), {"key": FIXTURES_DOWN_KEY})
    opened = int(session.execute(text(OPEN_FIXTURE_BREAKERS_SQL), {"names": list(FIXTURE_SOURCES)}).scalar_one())
    params = {"key": FIXTURES_DOWN_KEY, "now": now}
    if opened == len(FIXTURE_SOURCES):
        if session.execute(text(OPEN_PROBLEM_SQL), params).first() is not None:
            notify(FIXTURES_DOWN_TEXT, severity=Severity.CRITICAL)
    elif brought_items and session.execute(text(CLOSE_PROBLEM_SQL), params).first() is not None:
        notify(FIXTURES_BACK_TEXT, severity=Severity.INFO)


def _within_zero_grace(session: Any, source: str, now: datetime, days: int) -> bool:
    """Whether the source is still inside its quiet window: 7 days from its last run with records.

    A source that has never brought a record counts from its first run, so a brand-new adapter is
    not accused on its first quiet day, and a source that stays empty for a week is.
    """
    last_records, first_run = session.execute(text(GRACE_BASELINE_SQL), {"source": source}).one()
    baseline = last_records or first_run
    return baseline is None or now - baseline < timedelta(days=days)


def record_live_cycle(session: Any, *, status: str, items_found: int, finished_at: datetime) -> None:
    """Record one live poller cycle on the ``live_poller`` row, with no breaker (D5 contract).

    The poller has its own failure handling per source (``live_source_state``, the watchdog), and an
    open breaker would stop a live match's polling, so this never sets ``breaker_opened_at``.
    The caller bumps ``sources``, last in its transaction, so A13's run list shows the cycle.
    An idle cycle (not failed, no items) leaves the row as it is.
    """
    if status == "failed":
        session.execute(text(LIVE_FAILURE_SQL))
    elif items_found > 0:
        session.execute(text(SUCCESS_SQL), {"name": LIVE_POLLER, "finished_at": finished_at})


def source_is_paused(session: Any, source: str, *, now: datetime | None = None) -> bool:
    """``is_enabled = false``, an open breaker, or ``paused_until`` in the future (R17)."""
    row = session.execute(
        text("SELECT is_enabled, paused_until, breaker_opened_at FROM sources WHERE name = :name"),
        {"name": source},
    ).first()
    if row is None:
        return False
    enabled, paused_until, breaker_opened_at = row
    if not enabled or breaker_opened_at is not None:
        return True
    return bool(paused_until is not None and paused_until > (now or datetime.now(UTC)))


def source_is_retired(session: Any, source: str) -> bool:
    """``sources.retired_at`` is set (D7 research R8): the source never runs again until ``unretire-source``.

    Unlike a pause, it holds for a manual run too, and the beat entry stays so that bringing the source
    back needs no deploy.
    """
    row = session.execute(text("SELECT retired_at FROM sources WHERE name = :name"), {"name": source}).first()
    return row is not None and row[0] is not None
