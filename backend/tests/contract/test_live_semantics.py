"""``/v1/live`` window, statuses and index use (T042)."""

from __future__ import annotations

from datetime import date, timedelta

import pytest
from sqlalchemy import text
from sqlalchemy.dialects import postgresql

from app.db.models import Match
from app.services.live import live_window_query, poll_window_query


def _match(label: str, kickoff, **fields) -> Match:
    return Match(
        source="legacy",
        match_date=date(2026, 10, 28),
        kickoff_at=kickoff,
        competition_name="كأس الاختبار",
        home_team_name=f"{label} home",
        away_team_name=f"{label} away",
        locked_fields=[],
        **fields,
    )


@pytest.mark.asyncio
async def test_window_is_closed_at_both_ends_and_skips_settled_feed_rows(session, public_client, frozen_now):
    rows = {
        "lower-edge": _match("lower-edge", frozen_now - timedelta(minutes=150)),
        "upper-edge": _match("upper-edge", frozen_now + timedelta(minutes=10)),
        "too-early": _match("too-early", frozen_now - timedelta(minutes=150, seconds=1)),
        "too-late": _match("too-late", frozen_now + timedelta(minutes=10, seconds=1)),
        "feed-live": _match(
            "feed-live",
            frozen_now - timedelta(minutes=30),
            status="live",
            status_source="feed",
            period="1H",
            minute="30",
            home_score=1,
            away_score=0,
        ),
        "feed-finished": _match(
            "feed-finished",
            frozen_now - timedelta(minutes=100),
            status="finished",
            status_source="feed",
            home_score=2,
            away_score=2,
        ),
    }
    session.add_all(rows.values())
    await session.commit()

    resp = await public_client.get("/v1/live")
    assert resp.status_code == 200
    by_id = {item["match_id"]: item for item in resp.json()["data"]}

    assert rows["lower-edge"].id in by_id
    assert rows["upper-edge"].id in by_id
    assert rows["too-early"].id not in by_id
    assert rows["too-late"].id not in by_id
    assert rows["feed-finished"].id not in by_id

    live = by_id[rows["feed-live"].id]
    assert (live["status"], live["estimated"], live["minute"]) == ("live", False, "30")
    assert live["score"]["home"] == 1

    upcoming = by_id[rows["upper-edge"].id]
    assert (upcoming["status"], upcoming["estimated"], upcoming["score"]) == ("scheduled", False, None)


async def _only_the_live_window_index(session) -> None:
    """Leave the planner the partial index as the only way into ``kickoff_at`` (B1-R1-26).

    ``matches_kickoff_at_idx`` covers the same range at about the same cost, so which one the planner
    picks shifts with the table's statistics, and a long test run flipped it. What can regress is the
    query's status filter no longer implying the index's predicate; without the general index (dropped
    inside the test's transaction, which is rolled back) the plan names the partial index only if it can
    be used. ``lock_timeout``: fail fast rather than wait on another connection's lock on ``matches``.
    """
    await session.execute(text("SET LOCAL enable_seqscan = off"))
    await session.execute(text("SET LOCAL lock_timeout = '5s'"))
    await session.execute(text("DROP INDEX matches_kickoff_at_idx"))


@pytest.mark.asyncio
async def test_query_uses_the_live_window_index(session, frozen_now):
    stmt = live_window_query(frozen_now).compile(dialect=postgresql.dialect(), compile_kwargs={"literal_binds": True})
    await _only_the_live_window_index(session)
    plan = "\n".join((await session.execute(text(f"EXPLAIN {stmt}"))).scalars())  # noqa: S608 - compiled locally
    assert "matches_live_window_idx" in plan, plan


@pytest.mark.asyncio
async def test_the_poll_window_uses_the_live_window_index_too(session, frozen_now):
    stmt = poll_window_query(frozen_now).compile(dialect=postgresql.dialect(), compile_kwargs={"literal_binds": True})
    await _only_the_live_window_index(session)
    plan = "\n".join((await session.execute(text(f"EXPLAIN {stmt}"))).scalars())  # noqa: S608 - compiled locally
    assert "matches_live_window_idx" in plan, plan


@pytest.mark.asyncio
async def test_a_postponed_match_in_the_window_is_served_as_stored_and_not_polled(session, public_client, frozen_now):
    postponed = _match(
        "postponed", frozen_now - timedelta(minutes=30), status="postponed", status_source="feed", status_label="تأجيل"
    )
    session.add(postponed)
    await session.commit()

    resp = await public_client.get("/v1/live")

    item = next(row for row in resp.json()["data"] if row["match_id"] == postponed.id)
    assert (item["status"], item["estimated"], item["score"], item["minute"]) == ("postponed", False, None, None)
    assert item["status_label"] == "تأجيل"
    polled = (await session.execute(poll_window_query(frozen_now))).scalars().all()
    assert postponed.id not in {row.id for row in polled}
