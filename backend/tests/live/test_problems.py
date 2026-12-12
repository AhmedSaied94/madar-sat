"""Each live problem's alert carries its severity (T028, D7 research R9's table)."""

from __future__ import annotations

from datetime import UTC, datetime, timedelta

import pytest

from app.adapters.alerts import Severity
from app.live.problems import _CLOSED, _OPENED, ProblemAlert, close_problem, open_problem, sync_problems

NOW = datetime(2026, 11, 4, 20, 0, tzinfo=UTC)

# One key per kind in ``_OPENED``; the subject is whatever the kind names (a source, a match, a host).
OPENED_SEVERITY = {
    "both_down": Severity.CRITICAL,
    "push": Severity.CRITICAL,
    "format:filgoal": Severity.WARNING,
    "down:yallakora": Severity.WARNING,
    "unknown_status:goal": Severity.WARNING,
    "disagree:7": Severity.WARNING,
    "stuck:7": Severity.WARNING,
    "fulltime:7": Severity.WARNING,
    "stale:7": Severity.WARNING,
    "robots:www.filgoal.com": Severity.WARNING,
}


def test_the_table_names_every_kind_of_problem():
    assert {key.partition(":")[0] for key in OPENED_SEVERITY} == set(_OPENED) == set(_CLOSED)


@pytest.mark.parametrize(("key", "severity"), OPENED_SEVERITY.items(), ids=OPENED_SEVERITY.keys())
def test_opening_a_problem_alerts_at_its_severity(sync_session, key, severity):
    alert = open_problem(sync_session, key, NOW)

    assert isinstance(alert, ProblemAlert)
    assert alert.severity is severity
    assert alert.text == _OPENED[key.partition(":")[0]].format(subject=key.partition(":")[2])


@pytest.mark.parametrize("key", OPENED_SEVERITY.keys())
def test_every_recovery_goes_to_the_digest(sync_session, key):
    open_problem(sync_session, key, NOW)

    alert = close_problem(sync_session, key, NOW + timedelta(minutes=1))

    assert alert is not None
    assert alert.severity is Severity.INFO
    assert alert.text == _CLOSED[key.partition(":")[0]].format(subject=key.partition(":")[2])


def test_the_saved_page_stays_in_the_text(sync_session):
    alert = open_problem(sync_session, "format:yallakora", NOW, raw_ref="/srv/raw/live_poller/2026-11-04/9")

    assert alert is not None
    assert alert.text.endswith("/srv/raw/live_poller/2026-11-04/9")
    assert alert.severity is Severity.WARNING


def test_a_batch_keeps_each_alerts_own_severity(sync_session):
    open_problem(sync_session, "down:filgoal", NOW)

    alerts = sync_problems(sync_session, opened=["both_down"], closed=["down:filgoal"], now=NOW)

    assert [alert.severity for alert in alerts] == [Severity.CRITICAL, Severity.INFO]


def test_nothing_to_say_is_still_nothing(sync_session):
    assert close_problem(sync_session, "both_down", NOW) is None
    assert sync_problems(sync_session, closed=["push"], now=NOW) == []
