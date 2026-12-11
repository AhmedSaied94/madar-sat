"""The breaker, the zero-items alarm and the ``sources`` bump (T057, R17)."""

from __future__ import annotations

import json
from datetime import UTC, datetime

import pytest
from sqlalchemy import text

from app.adapters.alerts import Severity
from app.adapters.health import record_live_cycle, record_run, source_is_paused
from tests.adapters.helpers import dataset_versions

NOW = datetime(2026, 11, 7, 12, 0, tzinfo=UTC)


def _row(sync_session) -> tuple:
    return sync_session.execute(
        text(
            "SELECT consecutive_failures, breaker_opened_at, last_success_at, last_zero_alert_on "
            "FROM sources WHERE name = 'livesoccertv'"
        )
    ).one()


class Recorder:
    """Stands in for ``send_alert``: the texts in ``sent``, and each one's severity beside it."""

    def __init__(self) -> None:
        self.sent: list[str] = []
        self.severities: list[Severity] = []

    def __call__(self, text_: str, *, severity: Severity) -> bool:
        self.sent.append(text_)
        self.severities.append(severity)
        return True

    def by_severity(self, severity: Severity) -> list[str]:
        return [text_ for text_, level in zip(self.sent, self.severities, strict=True) if level is severity]


def test_a_failed_run_increments_the_failures(sync_session) -> None:
    alerts = Recorder()
    record_run(
        sync_session,
        source="livesoccertv",
        status="failed",
        items_found=0,
        finished_at=NOW,
        alert=alerts,
        now=NOW,
    )
    assert _row(sync_session)[0] == 1
    assert alerts.sent == []


def test_a_success_resets_the_count_and_sets_last_success(sync_session) -> None:
    for _ in range(2):
        record_run(
            sync_session,
            source="livesoccertv",
            status="failed",
            items_found=0,
            finished_at=NOW,
            alert=Recorder(),
            now=NOW,
        )
    record_run(
        sync_session,
        source="livesoccertv",
        status="succeeded",
        items_found=5,
        finished_at=NOW,
        alert=Recorder(),
        now=NOW,
    )

    failures, breaker, last_success, _ = _row(sync_session)
    assert failures == 0
    assert breaker is None
    assert last_success is not None


def test_the_third_failure_opens_the_breaker_and_alerts_once(sync_session) -> None:
    alerts = Recorder()
    for _ in range(3):
        record_run(
            sync_session, source="livesoccertv", status="failed", items_found=0, finished_at=NOW, alert=alerts, now=NOW
        )

    failures, breaker, _, _ = _row(sync_session)
    assert failures == 3
    assert breaker is not None
    assert len(alerts.sent) == 1
    assert "livesoccertv" in alerts.sent[0]

    # A fourth failure keeps the breaker open without a second alert.
    record_run(
        sync_session, source="livesoccertv", status="failed", items_found=0, finished_at=NOW, alert=alerts, now=NOW
    )
    assert len(alerts.sent) == 1


def test_an_open_breaker_pauses_the_source(sync_session) -> None:
    for _ in range(3):
        record_run(
            sync_session,
            source="livesoccertv",
            status="failed",
            items_found=0,
            finished_at=NOW,
            alert=Recorder(),
            now=NOW,
        )
    assert source_is_paused(sync_session, "livesoccertv", now=NOW) is True


def test_a_stopped_run_touches_neither_the_breaker_nor_the_zero_alarm(sync_session) -> None:
    """FR-035: a run that stopped on purpose is not a failure and is not an empty source."""
    alerts = Recorder()

    health_outcome = record_run(
        sync_session,
        source="api_football",
        status="stopped",
        items_found=0,
        finished_at=NOW,
        pages=1,
        alert=alerts,
        now=NOW,
    )

    row = sync_session.execute(
        text(
            "SELECT consecutive_failures, breaker_opened_at, last_success_at, last_zero_alert_on "
            "FROM sources WHERE name = 'api_football'"
        )
    ).one()
    assert tuple(row) == (0, None, None, None)
    assert alerts.sent == []
    assert health_outcome.zero_alert_sent is False


def test_zero_items_with_pages_alerts_once_per_cairo_day(sync_session, monkeypatch: pytest.MonkeyPatch) -> None:
    # Keep the breaker out of this test: it is the alarm that is being measured.
    monkeypatch.setenv("SOURCE_BREAKER_THRESHOLD", "10")
    from app.adapters.config import get_adapter_settings

    get_adapter_settings.cache_clear()
    alerts = Recorder()
    record_run(
        sync_session,
        source="livesoccertv",
        status="succeeded",
        items_found=0,
        finished_at=NOW,
        pages=2,
        targets=1,
        alert=alerts,
        now=NOW,
    )
    assert len(alerts.sent) == 1
    assert "livesoccertv" in alerts.sent[0]
    assert _row(sync_session)[0] == 1

    record_run(
        sync_session,
        source="livesoccertv",
        status="succeeded",
        items_found=0,
        finished_at=NOW,
        pages=2,
        targets=1,
        alert=alerts,
        now=NOW,
    )
    assert len(alerts.sent) == 1  # same Cairo day: no second alarm

    tomorrow = datetime(2026, 11, 8, 12, 0, tzinfo=UTC)
    record_run(
        sync_session,
        source="livesoccertv",
        status="succeeded",
        items_found=0,
        finished_at=tomorrow,
        pages=2,
        targets=1,
        alert=alerts,
        now=tomorrow,
    )
    assert len(alerts.sent) == 2


def test_zero_items_without_pages_or_targets_is_not_an_alarm(sync_session) -> None:
    alerts = Recorder()
    record_run(
        sync_session, source="livesoccertv", status="succeeded", items_found=0, finished_at=NOW, alert=alerts, now=NOW
    )
    assert alerts.sent == []
    assert _row(sync_session)[0] == 0


def test_a_run_for_an_unknown_source_writes_nothing_but_keeps_the_bump(sync_session) -> None:
    """A source row is seeded in 0001; an unknown name never crashes the run's transaction."""
    before = dataset_versions(sync_session)["sources"]
    outcome = record_run(
        sync_session,
        source="livesoccertv",
        status="failed",
        items_found=0,
        finished_at=NOW,
        alert=Recorder(),
        now=NOW,
    )
    assert outcome.consecutive_failures == 1
    assert dataset_versions(sync_session)["sources"] == before + 1


def test_every_run_bumps_the_sources_dataset(sync_session) -> None:
    """A13's ``ETag`` is built from ``sources``, so each run must move it (R12, R17)."""
    before = dataset_versions(sync_session)["sources"]
    record_run(
        sync_session,
        source="livesoccertv",
        status="succeeded",
        items_found=3,
        finished_at=NOW,
        alert=Recorder(),
        now=NOW,
    )
    assert dataset_versions(sync_session)["sources"] == before + 1


# --- record_live_cycle (D5 T045): the poller's health, with no breaker --------------------------


def _live_row(sync_session) -> tuple:
    # 0007 seeds the row; the insert keeps these tests independent of it.
    sync_session.execute(
        text("INSERT INTO sources (name, kind) VALUES ('live_poller', 'internal') ON CONFLICT (name) DO NOTHING")
    )
    return _live_values(sync_session)


def _live_values(sync_session) -> tuple:
    return sync_session.execute(
        text("SELECT consecutive_failures, breaker_opened_at, last_success_at FROM sources WHERE name = 'live_poller'")
    ).one()


def test_a_failed_live_cycle_counts_and_never_opens_the_breaker(sync_session) -> None:
    _live_row(sync_session)
    for _ in range(10):  # far past SOURCE_BREAKER_THRESHOLD
        record_live_cycle(sync_session, status="failed", items_found=0, finished_at=NOW)

    failures, breaker_opened_at, last_success_at = _live_values(sync_session)
    assert failures == 10
    assert breaker_opened_at is None
    assert last_success_at is None


def test_a_good_live_cycle_resets_the_count_and_moves_last_success(sync_session) -> None:
    _live_row(sync_session)
    record_live_cycle(sync_session, status="failed", items_found=0, finished_at=NOW)
    record_live_cycle(sync_session, status="succeeded", items_found=4, finished_at=NOW)

    assert _live_values(sync_session) == (0, None, NOW)


def test_a_cycle_with_no_items_and_no_failure_changes_nothing(sync_session) -> None:
    """The poller reports an empty page as ``failed`` itself; an idle cycle says nothing about health."""
    _live_row(sync_session)
    record_live_cycle(sync_session, status="failed", items_found=0, finished_at=NOW)
    record_live_cycle(sync_session, status="succeeded", items_found=0, finished_at=NOW)

    assert _live_values(sync_session) == (1, None, None)


def test_a_live_cycle_leaves_the_datasets_alone(sync_session) -> None:
    """One cycle a minute must not move A13's ``ETag``; the poller bumps when something changed."""
    _live_row(sync_session)
    before = dataset_versions(sync_session)
    record_live_cycle(sync_session, status="succeeded", items_found=4, finished_at=NOW)

    assert dataset_versions(sync_session) == before


def _sporteventz_row(sync_session) -> tuple:
    return sync_session.execute(
        text("SELECT consecutive_failures, breaker_opened_at FROM sources WHERE name = 'sporteventz'")
    ).one()


def test_a_failed_sporteventz_run_inside_the_quiet_grace_still_counts(
    sync_session, monkeypatch: pytest.MonkeyPatch
) -> None:
    """B2-R1-1, FR-037: the 7-day grace covers a valid empty answer only, never a failed run."""
    from app.adapters.config import get_adapter_settings

    monkeypatch.setenv("SOURCE_BREAKER_THRESHOLD", "3")  # an earlier test leaves a cached 10
    get_adapter_settings.cache_clear()
    sync_session.execute(
        text("UPDATE sources SET consecutive_failures = 0, breaker_opened_at = NULL WHERE name = 'sporteventz'")
    )
    # A run with records an hour ago, so the source is well inside its quiet window.
    sync_session.execute(
        text(
            "INSERT INTO import_runs (source, started_at, finished_at, status, items_found) "
            "VALUES ('sporteventz', :at, :at, 'succeeded', 40)"
        ),
        {"at": NOW.replace(hour=11)},
    )
    alerts = Recorder()

    for _ in range(3):
        record_run(
            sync_session,
            source="sporteventz",
            status="failed",
            items_found=0,
            finished_at=NOW,
            pages=8,
            alert=alerts,
            now=NOW,
        )

    failures, breaker = _sporteventz_row(sync_session)
    assert failures == 3
    assert breaker is not None
    assert alerts.sent == ["⛔ المصدر ‹sporteventz› متوقف بعد ‹3› محاولات فاشلة"]


def test_a_valid_empty_sporteventz_run_inside_the_grace_is_quiet(sync_session) -> None:
    sync_session.execute(
        text("UPDATE sources SET consecutive_failures = 0, breaker_opened_at = NULL WHERE name = 'sporteventz'")
    )
    sync_session.execute(
        text(
            "INSERT INTO import_runs (source, started_at, finished_at, status, items_found) "
            "VALUES ('sporteventz', :at, :at, 'succeeded', 40)"
        ),
        {"at": NOW.replace(hour=11)},
    )
    alerts = Recorder()

    record_run(
        sync_session,
        source="sporteventz",
        status="succeeded",
        items_found=0,
        finished_at=NOW,
        pages=8,
        alert=alerts,
        now=NOW,
    )

    assert _sporteventz_row(sync_session) == (0, None)
    assert alerts.sent == []


# --- severities, recoveries and every fixture source down (D7 T042, R9) ---------------------------

FIXTURE_SOURCES = ("ysscores", "livesoccertv", "yallakora")


@pytest.fixture
def threshold_three(monkeypatch: pytest.MonkeyPatch) -> None:
    """An earlier test leaves a cached threshold of 10; these count to the default 3."""
    from app.adapters.config import get_adapter_settings

    monkeypatch.setenv("SOURCE_BREAKER_THRESHOLD", "3")
    get_adapter_settings.cache_clear()
    yield
    get_adapter_settings.cache_clear()


def _reset(sync_session, *sources: str) -> None:
    sync_session.execute(
        text(
            "UPDATE sources SET consecutive_failures = 0, breaker_opened_at = NULL, last_success_at = NULL, "
            "last_zero_alert_on = NULL WHERE name = ANY(:names)"
        ),
        {"names": list(sources)},
    )


def _open_breaker(sync_session, source: str) -> None:
    sync_session.execute(
        text("UPDATE sources SET consecutive_failures = 3, breaker_opened_at = :at WHERE name = :name"),
        {"at": NOW.replace(hour=9), "name": source},
    )


def _logged_run(sync_session, source: str, *, finished_at: datetime, **health: bool) -> None:
    """One earlier run of ``source`` whose compact log says what its health step did (``_compact_log``)."""
    log = {
        "health": {
            "consecutive_failures": 3,
            "breaker_opened": health.get("breaker_opened", False),
            "zero_items_alert": health.get("zero_items_alert", False),
        }
    }
    sync_session.execute(
        text(
            "INSERT INTO import_runs (source, started_at, finished_at, status, items_found, log) "
            "VALUES (:source, :at, :at, 'failed', 0, CAST(:log AS jsonb))"
        ),
        {"source": source, "at": finished_at, "log": json.dumps(log)},
    )


def _problem(sync_session, key: str) -> tuple | None:
    return sync_session.execute(
        text("SELECT opened_at, closed_at, alerted_at, recovered_alerted_at FROM live_problems WHERE key = :key"),
        {"key": key},
    ).first()


def _fail(sync_session, source: str, alerts: Recorder, *, times: int = 1) -> None:
    for _ in range(times):
        record_run(sync_session, source=source, status="failed", items_found=0, finished_at=NOW, alert=alerts, now=NOW)


def _succeed(sync_session, source: str, alerts: Recorder) -> None:
    record_run(sync_session, source=source, status="succeeded", items_found=5, finished_at=NOW, alert=alerts, now=NOW)


def test_the_breaker_alert_is_a_warning(sync_session, threshold_three) -> None:
    _reset(sync_session, "livesoccertv")
    alerts = Recorder()

    _fail(sync_session, "livesoccertv", alerts, times=3)

    assert alerts.severities == [Severity.WARNING]
    assert alerts.sent == ["⛔ المصدر ‹livesoccertv› متوقف بعد ‹3› محاولات فاشلة"]


def test_the_zero_items_alert_is_a_warning(sync_session, threshold_three) -> None:
    _reset(sync_session, "livesoccertv")
    alerts = Recorder()

    record_run(
        sync_session,
        source="livesoccertv",
        status="succeeded",
        items_found=0,
        finished_at=NOW,
        pages=2,
        alert=alerts,
        now=NOW,
    )

    assert alerts.severities == [Severity.WARNING]
    assert alerts.sent == ["⚠️ المصدر ‹livesoccertv› لم يجد أي عناصر"]


def test_items_after_a_breaker_that_was_resumed_send_one_info_recovery(sync_session, threshold_three) -> None:
    """Resume (B1) clears the breaker and the count, so the run log is what remembers the alert."""
    _reset(sync_session, "livesoccertv")
    sync_session.execute(
        text("UPDATE sources SET last_success_at = :at WHERE name = 'livesoccertv'"), {"at": NOW.replace(hour=6)}
    )
    _logged_run(sync_session, "livesoccertv", finished_at=NOW.replace(hour=9), breaker_opened=True)
    alerts = Recorder()

    _succeed(sync_session, "livesoccertv", alerts)

    assert alerts.severities == [Severity.INFO]
    assert alerts.sent == ["✅ المصدر ‹livesoccertv› جلب عناصر من جديد."]

    # The next good run has nothing to recover from.
    _succeed(sync_session, "livesoccertv", alerts)
    assert len(alerts.sent) == 1


def test_items_after_a_zero_items_alert_send_an_info_recovery(sync_session, threshold_three) -> None:
    _reset(sync_session, "yallakora")
    _logged_run(sync_session, "yallakora", finished_at=NOW.replace(hour=8), zero_items_alert=True)
    alerts = Recorder()

    _succeed(sync_session, "yallakora", alerts)

    assert alerts.by_severity(Severity.INFO) == ["✅ المصدر ‹yallakora› جلب عناصر من جديد."]


def test_a_recovery_with_the_breaker_still_open_says_it_waits_for_resume(sync_session, threshold_three) -> None:
    """A manual run can bring items while the breaker stays open; the beat still skips the source."""
    _reset(sync_session, "livesoccertv")
    _open_breaker(sync_session, "livesoccertv")
    _logged_run(sync_session, "livesoccertv", finished_at=NOW.replace(hour=9), breaker_opened=True)
    alerts = Recorder()

    _succeed(sync_session, "livesoccertv", alerts)

    assert alerts.severities == [Severity.INFO]
    assert alerts.sent == ["✅ المصدر ‹livesoccertv› جلب عناصر من جديد، والقاطع ما زال مفتوحًا حتى الاستئناف."]


def test_items_after_quiet_failures_send_nothing(sync_session, threshold_three) -> None:
    """Two failures below the threshold raised no alert, so there is no recovery to report."""
    _reset(sync_session, "livesoccertv")
    _logged_run(sync_session, "livesoccertv", finished_at=NOW.replace(hour=9))
    alerts = Recorder()

    _succeed(sync_session, "livesoccertv", alerts)

    assert alerts.sent == []


def test_an_alert_before_the_last_success_is_not_recovered_again(sync_session, threshold_three) -> None:
    _reset(sync_session, "livesoccertv")
    _logged_run(sync_session, "livesoccertv", finished_at=NOW.replace(hour=7), breaker_opened=True)
    sync_session.execute(
        text("UPDATE sources SET last_success_at = :at WHERE name = 'livesoccertv'"), {"at": NOW.replace(hour=8)}
    )
    alerts = Recorder()

    _succeed(sync_session, "livesoccertv", alerts)

    assert alerts.sent == []


def test_every_fixture_source_down_is_one_critical(sync_session, threshold_three) -> None:
    _reset(sync_session, *FIXTURE_SOURCES)
    sync_session.execute(text("DELETE FROM live_problems WHERE key = 'fixtures_down'"))
    _open_breaker(sync_session, "ysscores")
    _open_breaker(sync_session, "livesoccertv")
    alerts = Recorder()

    _fail(sync_session, "yallakora", alerts, times=3)

    assert alerts.by_severity(Severity.WARNING) == ["⛔ المصدر ‹yallakora› متوقف بعد ‹3› محاولات فاشلة"]
    assert alerts.by_severity(Severity.CRITICAL) == [
        "⛔ كل مصادر المباريات متوقفة (ysscores وlivesoccertv وyallakora): "
        "لن تصل مباريات ولا قنوات جديدة حتى يعود أحدها."
    ]
    opened_at, closed_at, alerted_at, _ = _problem(sync_session, "fixtures_down")
    assert opened_at == NOW and alerted_at == NOW and closed_at is None

    # Not repeated: more failures, on any of the three, while the problem is open.
    _fail(sync_session, "yallakora", alerts)
    _fail(sync_session, "ysscores", alerts)
    assert len(alerts.by_severity(Severity.CRITICAL)) == 1


def test_two_fixture_sources_down_is_not_critical(sync_session, threshold_three) -> None:
    _reset(sync_session, *FIXTURE_SOURCES)
    sync_session.execute(text("DELETE FROM live_problems WHERE key = 'fixtures_down'"))
    _open_breaker(sync_session, "ysscores")
    alerts = Recorder()

    _fail(sync_session, "livesoccertv", alerts, times=3)

    assert alerts.by_severity(Severity.CRITICAL) == []
    assert _problem(sync_session, "fixtures_down") is None


def test_other_sources_breakers_do_not_count(sync_session, threshold_three) -> None:
    """sporteventz brings other sports only; its breaker says nothing about football fixtures."""
    _reset(sync_session, *FIXTURE_SOURCES, "sporteventz")
    sync_session.execute(text("DELETE FROM live_problems WHERE key = 'fixtures_down'"))
    _open_breaker(sync_session, "ysscores")
    _open_breaker(sync_session, "livesoccertv")
    alerts = Recorder()

    _fail(sync_session, "sporteventz", alerts, times=3)

    assert alerts.by_severity(Severity.CRITICAL) == []


def test_one_fixture_source_back_closes_it_as_info_once(sync_session, threshold_three) -> None:
    _reset(sync_session, *FIXTURE_SOURCES)
    sync_session.execute(text("DELETE FROM live_problems WHERE key = 'fixtures_down'"))
    for source in FIXTURE_SOURCES[:2]:
        _open_breaker(sync_session, source)
    _fail(sync_session, "yallakora", Recorder(), times=3)
    # An editor resumes ysscores (B1 clears its breaker), and the run it queues brings items.
    _reset(sync_session, "ysscores")
    alerts = Recorder()

    _succeed(sync_session, "ysscores", alerts)

    assert alerts.by_severity(Severity.INFO) == ["✅ عاد مصدر واحد على الأقل من مصادر المباريات للعمل."]
    assert alerts.by_severity(Severity.CRITICAL) == []
    _, closed_at, _, recovered_alerted_at = _problem(sync_session, "fixtures_down")
    assert closed_at == NOW and recovered_alerted_at == NOW

    _succeed(sync_session, "ysscores", alerts)
    assert len(alerts.by_severity(Severity.INFO)) == 1


def test_all_three_down_again_reopens_it(sync_session, threshold_three) -> None:
    _reset(sync_session, *FIXTURE_SOURCES)
    sync_session.execute(
        text(
            "INSERT INTO live_problems (key, opened_at, closed_at, alerted_at, recovered_alerted_at) "
            "VALUES ('fixtures_down', :then, :then, :then, :then) "
            "ON CONFLICT (key) DO UPDATE SET closed_at = :then, recovered_alerted_at = :then"
        ),
        {"then": NOW.replace(hour=1)},
    )
    for source in FIXTURE_SOURCES[:2]:
        _open_breaker(sync_session, source)
    alerts = Recorder()

    _fail(sync_session, "yallakora", alerts, times=3)

    assert len(alerts.by_severity(Severity.CRITICAL)) == 1
    opened_at, closed_at, _, recovered_alerted_at = _problem(sync_session, "fixtures_down")
    assert opened_at == NOW and closed_at is None and recovered_alerted_at is None


def test_a_resumed_source_that_fails_again_keeps_it_open(sync_session, threshold_three) -> None:
    """A resume clears a breaker without proving anything: only a run with items closes the problem."""
    _reset(sync_session, *FIXTURE_SOURCES)
    sync_session.execute(text("DELETE FROM live_problems WHERE key = 'fixtures_down'"))
    for source in FIXTURE_SOURCES[:2]:
        _open_breaker(sync_session, source)
    _fail(sync_session, "yallakora", Recorder(), times=3)
    _reset(sync_session, "ysscores")  # resumed in A13
    alerts = Recorder()

    _fail(sync_session, "ysscores", alerts)

    assert alerts.sent == []
    _, closed_at, _, _ = _problem(sync_session, "fixtures_down")
    assert closed_at is None

    # Its breaker opens again: all three are down, but the problem never closed, so no second critical.
    _fail(sync_session, "ysscores", alerts, times=2)
    assert alerts.by_severity(Severity.CRITICAL) == []
