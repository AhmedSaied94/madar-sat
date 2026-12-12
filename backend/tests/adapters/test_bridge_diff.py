"""The bridge's daily diff: rules, query, the stored row and the task (D7 T043, research R8).

Rows are seeded per case on PostgreSQL, in the test's rolled-back transaction. The day is far in the
future, so no snapshot or other test's row falls in it.
"""

from __future__ import annotations

from datetime import UTC, date, datetime, timedelta
from typing import Any

import pytest
import redis
from sqlalchemy import func, select, text

from app.adapters import bridge_diff
from app.adapters.alerts import Severity
from app.adapters.bridge_diff import (
    DiffInput,
    DiffLink,
    DiffMatch,
    compute,
    day_ending,
    load,
    pipeline_count,
    save,
)
from app.db.models import BridgeDiffReport, Channel, ImportRun, Match, MatchChannel, MatchExternalId, UnresolvedName

# March: Cairo is UTC+2, so the Cairo day 2031-03-10 runs from 22:00 UTC on the 9th to 22:00 on the 10th.
DAY = date(2031, 3, 10)
KICKOFF = datetime(2031, 3, 10, 17, 0, tzinfo=UTC)  # 19:00 Cairo


# --- seeding ------------------------------------------------------------------------------------


def _match(
    session: Any,
    *,
    source: str = "legacy",
    kickoff: datetime | None = KICKOFF,
    sport: str = "football",
    status: str = "scheduled",
    home: str = "الأهلي",
    away: str = "الزمالك",
    locked: tuple[str, ...] = (),
    manual_status: bool = False,
) -> Match:
    status_source = "manual" if manual_status or status != "scheduled" else "clock"
    match = Match(
        sport=sport,
        source=source,
        match_date=(kickoff or KICKOFF).astimezone(bridge_diff.CAIRO).date(),
        kickoff_at=kickoff,
        competition_name="الدوري المصري الممتاز",
        home_team_name=home,
        away_team_name=away,
        status=status,
        status_source=status_source,
        time_tbd=kickoff is None,
        locked_fields=list(locked),
    )
    session.add(match)
    session.flush()
    return match


def _external(session: Any, match: Match, source: str, external_id: str, url: str | None = None) -> None:
    session.add(MatchExternalId(source=source, external_id=external_id, match_id=match.id, url=url))
    session.flush()


def _channel(session: Any, name: str, *, placeholder: bool = False, deleted: bool = False) -> Channel:
    channel = Channel(kind="platform", name=name)
    if placeholder:
        channel.placeholder_source = "livesoccertv"
    if deleted:
        channel.deleted_at = KICKOFF - timedelta(days=30)
    session.add(channel)
    session.flush()
    return channel


def _link(
    session: Any,
    match: Match,
    channel: Channel,
    *,
    imported_by: str | None,
    hidden: bool = False,
    source: str | None = None,
) -> None:
    session.add(
        MatchChannel(
            match_id=match.id,
            channel_id=channel.id,
            source=source or imported_by or "manual",
            imported_by=imported_by,
            is_hidden=hidden,
        )
    )
    session.flush()


def _unresolved(
    session: Any, name: str, *, source: str = "legacy", kind: str = "team", seen: datetime = KICKOFF
) -> None:
    session.add(
        UnresolvedName(
            source=source,
            kind=kind,
            name=name,
            name_norm=name,
            context={},
            first_seen_at=seen,
            last_seen_at=seen,
        )
    )
    session.flush()


def _bridge_ran(
    session: Any, *, at: datetime = KICKOFF - timedelta(hours=6), status: str = "succeeded", items: int = 40
) -> None:
    session.add(ImportRun(source="legacy", started_at=at, finished_at=at, status=status, items_found=items))
    session.flush()


def _report(session: Any, day: date = DAY) -> bridge_diff.DiffReport:
    return compute(load(session, day))


@pytest.fixture
def ran(sync_session) -> None:
    """The bridge ran that day, so the day is evidence at all."""
    _bridge_ran(sync_session)


def _ids(entries: list[dict[str, Any]]) -> list[int]:
    return [int(entry["match_id"]) for entry in entries]


# --- the three gaps -----------------------------------------------------------------------------


def test_a_bridge_only_match_is_missing(sync_session, ran) -> None:
    match = _match(sync_session)

    report = _report(sync_session)

    assert report.counts["missing_matches"] == 1
    assert _ids(report.gaps["missing_matches"]) == [match.id]
    entry = report.gaps["missing_matches"][0]
    assert entry["home"] == "الأهلي" and entry["away"] == "الزمالك"
    assert entry["kickoff_at"] == KICKOFF.isoformat()
    assert report.clean is False


def test_the_bridges_own_ysscores_id_does_not_count_as_ysscores_knowing_it(sync_session, ran) -> None:
    """The bridge records ``ysMatchId`` as an ysscores id with no URL; only ysscores' own run sets one."""
    match = _match(sync_session)
    _external(sync_session, match, "ysscores", "5802974", url=None)

    assert _ids(_report(sync_session).gaps["missing_matches"]) == [match.id]


@pytest.mark.parametrize(
    ("source", "url"),
    [("ysscores", "https://www.ysscores.com/ar/match/5802974"), ("yallakora", None), ("api_football", None)],
)
def test_a_bridge_match_another_source_found_is_not_missing(sync_session, ran, source: str, url: str | None) -> None:
    match = _match(sync_session)
    _external(sync_session, match, source, "x-1", url=url)

    assert _report(sync_session).counts["missing_matches"] == 0


def test_a_match_another_source_created_is_never_missing(sync_session, ran) -> None:
    match = _match(sync_session, source="ysscores")
    _link(sync_session, match, _channel(sync_session, "beIN SPORTS 1"), imported_by="legacy")
    _link(sync_session, match, _channel(sync_session, "beIN SPORTS 2"), imported_by="livesoccertv")

    report = _report(sync_session)

    assert report.counts["missing_matches"] == 0
    assert report.clean is True


def test_fewer_visible_channels_from_the_pipeline_than_from_the_bridge(sync_session, ran) -> None:
    match = _match(sync_session, source="ysscores")
    one, two, three = (_channel(sync_session, f"beIN SPORTS {n}") for n in (1, 2, 3))
    _link(sync_session, match, one, imported_by="legacy")
    _link(sync_session, match, two, imported_by="legacy")
    _link(sync_session, match, three, imported_by="livesoccertv")

    report = _report(sync_session)

    assert report.counts["fewer_channels"] == 1
    entry = report.gaps["fewer_channels"][0]
    assert (entry["match_id"], entry["bridge"], entry["pipeline"]) == (match.id, 2, 1)
    assert entry["channels"] == ["beIN SPORTS 1", "beIN SPORTS 2"]


def test_an_editors_link_counts_for_the_pipeline(sync_session, ran) -> None:
    match = _match(sync_session, source="ysscores")
    _link(sync_session, match, _channel(sync_session, "beIN SPORTS 1"), imported_by="legacy")
    _link(sync_session, match, _channel(sync_session, "SSC 1"), imported_by=None, source="manual")

    assert _report(sync_session).counts["fewer_channels"] == 0


def test_a_bridge_link_an_editor_edited_is_still_the_bridges(sync_session, ran) -> None:
    """An edit makes the row ``manual`` but keeps ``imported_by``: the bridge still brought it."""
    match = _match(sync_session, source="ysscores")
    _link(sync_session, match, _channel(sync_session, "beIN SPORTS 1"), imported_by="legacy", source="manual")

    assert _report(sync_session).counts["fewer_channels"] == 1


def test_the_pipeline_counts_only_the_visible_links_it_brought() -> None:
    """The contract's rule, limit included: a bridge-first channel LiveSoccerTV also lists isn't counted."""
    links = [
        DiffLink(1, 10, "beIN SPORTS 1", "livesoccertv", None),
        DiffLink(1, 11, "SSC 1", None, None),
        DiffLink(1, 12, "Placeholder TV", "livesoccertv", "placeholder"),
        DiffLink(1, 13, "قناة مخفية", None, "hidden"),
        DiffLink(1, 14, "beIN SPORTS 2", "legacy", None),
        DiffLink(1, 15, "Al Kass", "yallakora", None),
    ]

    assert pipeline_count(links) == 2


def test_a_missing_match_is_not_counted_again_for_its_channels(sync_session, ran) -> None:
    match = _match(sync_session)
    _link(sync_session, match, _channel(sync_session, "beIN SPORTS 1"), imported_by="legacy")

    report = _report(sync_session)

    assert (report.counts["missing_matches"], report.counts["fewer_channels"]) == (1, 0)


def test_a_legacy_unresolved_team_that_day_is_a_gap(sync_session, ran) -> None:
    _unresolved(sync_session, "نادي غير معروف")
    _unresolved(sync_session, "اسم من أمس", seen=KICKOFF - timedelta(days=1))
    _unresolved(sync_session, "قناة", kind="channel")
    _unresolved(sync_session, "فريق ysscores", source="ysscores")

    report = _report(sync_session)

    assert report.counts["unresolved_teams"] == 1
    assert [entry["name"] for entry in report.gaps["unresolved_teams"]] == ["نادي غير معروف"]


# --- explained gaps, listed apart ---------------------------------------------------------------


def test_a_hidden_bridge_channel_is_explained_not_counted(sync_session, ran) -> None:
    match = _match(sync_session, source="ysscores")
    _link(sync_session, match, _channel(sync_session, "قناة مخفية"), imported_by="legacy", hidden=True)
    sync_session.execute(text("INSERT INTO hidden_channel_names (name) VALUES ('اسم محجوب') ON CONFLICT DO NOTHING"))
    _link(sync_session, match, _channel(sync_session, "اسم محجوب"), imported_by="legacy")
    _link(sync_session, match, _channel(sync_session, "محذوفة", deleted=True), imported_by="legacy")

    report = _report(sync_session)

    assert report.counts["fewer_channels"] == 0
    assert report.counts["hidden_channels"] == 3
    assert sorted(entry["why"] for entry in report.explained["hidden_channels"]) == ["deleted", "hidden", "hidden"]
    assert report.clean is True


def test_a_bridge_link_to_a_placeholder_is_explained(sync_session, ran) -> None:
    match = _match(sync_session, source="ysscores")
    _link(sync_session, match, _channel(sync_session, "Placeholder TV", placeholder=True), imported_by="legacy")

    report = _report(sync_session)

    assert report.counts["fewer_channels"] == 0
    assert report.counts["placeholders"] == 1
    assert report.explained["placeholders"][0]["channel"] == "Placeholder TV"


@pytest.mark.parametrize(
    ("kwargs", "why"),
    [({"locked": ("kickoff_at",)}, "moved"), ({"manual_status": True}, "manual_status")],
)
def test_a_bridge_match_an_editor_moved_or_took_over_is_explained(
    sync_session, ran, kwargs: dict[str, Any], why: str
) -> None:
    match = _match(sync_session, **kwargs)

    report = _report(sync_session)

    assert report.counts["missing_matches"] == 0
    assert report.counts["edited_matches"] == 1
    entry = report.explained["edited_matches"][0]
    assert (entry["match_id"], entry["why"]) == (match.id, why)


# --- excluded and ignored -----------------------------------------------------------------------


@pytest.mark.parametrize("status", ["postponed", "cancelled"])
def test_a_postponed_or_cancelled_match_is_excluded(sync_session, ran, status: str) -> None:
    _match(sync_session, status=status)

    report = _report(sync_session)

    assert report.counts["missing_matches"] == report.counts["edited_matches"] == 0
    assert report.gaps["missing_matches"] == [] and report.explained["edited_matches"] == []


def test_other_sports_are_excluded(sync_session, ran) -> None:
    _match(sync_session, sport="basketball")

    assert _report(sync_session).counts["missing_matches"] == 0


def test_a_snapshot_legacy_row_before_the_window_is_ignored(sync_session, ran) -> None:
    _match(sync_session, kickoff=datetime(2026, 10, 20, 17, 0, tzinfo=UTC))

    assert _report(sync_session).counts["missing_matches"] == 0


def test_a_match_on_another_cairo_day_is_not_this_days(sync_session, ran) -> None:
    # 22:30 UTC on the 10th is 00:30 on the 11th in Cairo.
    _match(sync_session, kickoff=datetime(2031, 3, 10, 22, 30, tzinfo=UTC))
    late = _match(sync_session, kickoff=datetime(2031, 3, 9, 22, 30, tzinfo=UTC))  # 00:30 on the 10th

    assert _ids(_report(sync_session).gaps["missing_matches"]) == [late.id]


def test_a_match_with_no_kickoff_is_read_by_its_match_date(sync_session, ran) -> None:
    match = _match(sync_session, kickoff=None)

    assert _ids(_report(sync_session).gaps["missing_matches"]) == [match.id]


# --- clean, caps and the info line --------------------------------------------------------------


def test_clean_only_when_the_three_counts_are_zero(sync_session, ran) -> None:
    assert _report(sync_session).clean is True

    _unresolved(sync_session, "فريق")
    assert _report(sync_session).clean is False


def test_a_day_the_bridge_never_ran_is_not_clean(sync_session) -> None:
    """No bridge run means nothing was compared: zero gaps are no evidence (FR-037)."""
    _bridge_ran(sync_session, status="failed")
    _bridge_ran(sync_session, at=KICKOFF - timedelta(days=1))  # the day before

    report = _report(sync_session)

    assert report.counts["bridge_runs"] == 0
    assert report.clean is False
    assert report.info_line() == "تقرير الجسر 2031-03-10: لم ينجح أي تشغيل للجسر، فلا مقارنة"


def test_a_bridge_run_that_found_nothing_is_not_a_run(sync_session) -> None:
    """B2-R1-2: a run with pages but no items is a failure to health, so it compares nothing here either."""
    _bridge_ran(sync_session, items=0)
    _bridge_ran(sync_session, at=KICKOFF - timedelta(hours=3), status="partial", items=0)

    report = _report(sync_session)

    assert report.counts["bridge_runs"] == 0
    assert report.clean is False
    assert report.info_line() == "تقرير الجسر 2031-03-10: لم ينجح أي تشغيل للجسر، فلا مقارنة"

    _bridge_ran(sync_session, at=KICKOFF - timedelta(hours=1), status="partial", items=3)
    assert (_report(sync_session).counts["bridge_runs"], _report(sync_session).clean) == (1, True)


def test_gaps_are_capped_at_200_per_kind_and_the_counts_stay_exact() -> None:
    matches = [
        DiffMatch(
            id=index,
            sport="football",
            status="scheduled",
            status_source="clock",
            source="legacy",
            kickoff_at=KICKOFF,
            competition="x",
            home="a",
            away="b",
            locked_fields=(),
            known_elsewhere=False,
        )
        for index in range(1, 206)
    ]
    report = compute(DiffInput(day=DAY, matches=matches, links=[], unresolved=[], bridge_runs=1))

    assert report.counts["missing_matches"] == 205
    assert len(report.gaps["missing_matches"]) == 200
    assert _ids(report.gaps["missing_matches"])[:3] == [1, 2, 3]


def test_the_info_line_both_ways(sync_session, ran) -> None:
    assert _report(sync_session).info_line() == "تقرير الجسر 2031-03-10: نظيف"

    _match(sync_session)
    _unresolved(sync_session, "فريق")
    match = _match(sync_session, source="ysscores", home="الهلال", away="النصر")
    _link(sync_session, match, _channel(sync_session, "SSC 1"), imported_by="legacy")

    assert _report(sync_session).info_line() == (
        "تقرير الجسر 2031-03-10: مباريات ناقصة 1 · قنوات أقل 1 · فرق غير معروفة 1"
    )


def test_the_day_ending_is_cairos_even_after_midnight() -> None:
    # 21:30 UTC is 23:30 in Cairo in winter and 00:30 the next day in summer: both report the day ending.
    assert day_ending(datetime(2031, 1, 14, 21, 30, tzinfo=UTC)) == date(2031, 1, 14)
    assert day_ending(datetime(2031, 7, 14, 21, 30, tzinfo=UTC)) == date(2031, 7, 14)


# --- the stored row -----------------------------------------------------------------------------


def _stored(session: Any, day: date = DAY) -> BridgeDiffReport | None:
    return session.execute(
        select(BridgeDiffReport).where(BridgeDiffReport.day == day).execution_options(populate_existing=True)
    ).scalar_one_or_none()


def test_a_rerun_replaces_the_days_row(sync_session, ran) -> None:
    _match(sync_session)
    save(sync_session, _report(sync_session))
    first = _stored(sync_session)
    assert first is not None and first.clean is False and first.counts["missing_matches"] == 1

    for match in sync_session.scalars(select(Match).where(Match.source == "legacy", Match.match_date == DAY)):
        match.source = "ysscores"
    sync_session.flush()
    save(sync_session, _report(sync_session))

    assert (
        sync_session.scalar(select(func.count()).select_from(BridgeDiffReport).where(BridgeDiffReport.day == DAY)) == 1
    )
    second = _stored(sync_session)
    assert second is not None and second.clean is True and second.counts["missing_matches"] == 0
    assert second.gaps == {"missing_matches": [], "fewer_channels": [], "unresolved_teams": []}
    assert set(second.explained) == {"hidden_channels", "placeholders", "edited_matches"}


# --- the task -----------------------------------------------------------------------------------


@pytest.fixture
def task_env(monkeypatch: pytest.MonkeyPatch, sync_session) -> dict[str, Any]:
    """The task's own session joins the test transaction; alerts are recorded, the lock is the test Redis."""
    from sqlalchemy.orm import Session

    import app.db.session as db_session
    from app.adapters import alerts, tasks
    from app.workers.config import get_worker_settings

    def factory() -> Session:
        return Session(bind=sync_session.connection(), join_transaction_mode="create_savepoint")

    monkeypatch.setattr(db_session, "SyncSession", factory)
    sent: list[tuple[str, Severity]] = []
    monkeypatch.setattr(
        alerts, "send_alert", lambda text_, *, severity, client=None: sent.append((text_, severity)) or True
    )
    monkeypatch.setattr(tasks, "now_utc", lambda: datetime(2031, 3, 10, 21, 30, tzinfo=UTC))
    client = redis.Redis.from_url(get_worker_settings().broker_url)
    client.delete("lock:ops:bridge_diff")
    yield {"sent": sent, "redis": client}
    client.delete("lock:ops:bridge_diff")
    client.close()


def test_the_task_upserts_the_days_row_and_sends_one_info_line(sync_session, ran, task_env) -> None:
    from app.adapters.tasks import bridge_diff as task

    _match(sync_session)

    result = task.apply().get()

    assert result["day"] == "2031-03-10" and result["clean"] is False
    stored = _stored(sync_session)
    assert stored is not None and stored.counts["missing_matches"] == 1
    assert task_env["sent"] == [
        ("تقرير الجسر 2031-03-10: مباريات ناقصة 1 · قنوات أقل 0 · فرق غير معروفة 0", Severity.INFO)
    ]

    task.apply().get()  # the same day again replaces the row
    assert (
        sync_session.scalar(select(func.count()).select_from(BridgeDiffReport).where(BridgeDiffReport.day == DAY)) == 1
    )


def test_a_day_given_by_hand_is_that_day(sync_session, task_env) -> None:
    from app.adapters.tasks import bridge_diff as task

    assert task.apply(kwargs={"day": "2031-03-08"}).get()["day"] == "2031-03-08"
    assert _stored(sync_session, date(2031, 3, 8)) is not None


def test_the_task_holds_its_lock(sync_session, task_env) -> None:
    from app.adapters.tasks import bridge_diff as task

    task_env["redis"].set("lock:ops:bridge_diff", "someone-else", ex=60)

    assert task.apply().get() == {"skipped": True, "why": "lock_held"}
    assert _stored(sync_session) is None
    assert task_env["sent"] == []


def test_a_retired_bridge_has_no_diff(sync_session, ran, task_env) -> None:
    """Once retired, nothing is compared: no row and no daily line, until ``unretire-source``."""
    from app.adapters.tasks import bridge_diff as task

    sync_session.execute(text("UPDATE sources SET retired_at = :at WHERE name = 'legacy'"), {"at": KICKOFF})

    assert task.apply().get() == {"skipped": "retired"}
    assert _stored(sync_session) is None
    assert task_env["sent"] == []


def test_the_beat_entry_runs_at_2130_utc_on_imports() -> None:
    from app.adapters.schedule import BEAT_SCHEDULE
    from app.adapters.tasks import IngestionRouter

    entry = BEAT_SCHEDULE["bridge-diff"]
    assert entry["task"] == "ops.bridge_diff"
    assert entry["options"] == {"queue": "imports"}
    assert str(entry["schedule"]) == "<crontab: 30 21 * * * (m/h/dM/MY/d)>"
    assert IngestionRouter().route_for_task("ops.bridge_diff") == {"queue": "imports"}


def test_the_task_is_bound_with_the_base_retry() -> None:
    from app.adapters.tasks import bridge_diff as task
    from app.workers.base import BaseTask, Retryable

    assert isinstance(task, BaseTask)
    assert Retryable in task.autoretry_for
