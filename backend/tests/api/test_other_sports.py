"""FR-022 and SC-010: one sport, football, everywhere the app reads (T004, research R12)."""

from __future__ import annotations

from datetime import date, datetime, timedelta

from app.db.models import Match
from app.services.live import poll_window_query


def _match(label: str, kickoff: datetime, *, sport: str = "football", **fields) -> Match:
    return Match(
        source="legacy",
        sport=sport,
        match_date=date(2026, 11, 6),
        kickoff_at=kickoff,
        competition_name="دوري",
        home_team_name=f"{label} أ",
        away_team_name=f"{label} ب",
        locked_fields=[],
        **fields,
    )


async def _window(client, frozen_now) -> dict[str, dict]:
    response = await client.get(
        "/v1/matches",
        params={"from": frozen_now.isoformat(), "to": (frozen_now + timedelta(hours=3)).isoformat()},
    )
    assert response.status_code == 200, response.text
    return {row["home"]["name"]: row for row in response.json()["data"]}


async def test_matches_without_a_sport_returns_football_only(public_client, session, frozen_now):
    session.add_all(
        [
            _match("كرة", frozen_now + timedelta(hours=1)),
            _match("سلة", frozen_now + timedelta(hours=1), sport="basketball"),
        ]
    )
    await session.flush()

    rows = await _window(public_client, frozen_now)
    assert "كرة أ" in rows
    assert "سلة أ" not in rows


async def test_matches_with_a_sport_returns_that_sport(public_client, session, frozen_now):
    session.add_all(
        [
            _match("كرة", frozen_now + timedelta(hours=1)),
            _match("سلة", frozen_now + timedelta(hours=1), sport="basketball"),
        ]
    )
    await session.flush()

    response = await public_client.get(
        "/v1/matches",
        params={
            "from": frozen_now.isoformat(),
            "to": (frozen_now + timedelta(hours=3)).isoformat(),
            "sport": "basketball",
        },
    )
    assert response.status_code == 200, response.text
    names = {row["home"]["name"] for row in response.json()["data"]}
    assert names == {"سلة أ"}


async def test_live_returns_football_only(public_client, session, frozen_now):
    live = {"status": "live", "status_source": "feed", "period": "1H", "minute": "20", "home_score": 1, "away_score": 0}
    football = _match("كرة", frozen_now - timedelta(minutes=20), **live)
    basketball = _match("سلة", frozen_now - timedelta(minutes=20), sport="basketball", **live)
    session.add_all([football, basketball])
    await session.flush()

    body = (await public_client.get("/v1/live")).json()["data"]
    labels = {row["match_id"] for row in body}
    assert football.id in labels
    assert basketball.id not in labels


async def test_the_poller_and_the_watchdog_never_see_another_sport(session, frozen_now):
    session.add_all(
        [
            _match("كرة", frozen_now - timedelta(minutes=20), status="live", status_source="feed"),
            _match(
                "سلة",
                frozen_now - timedelta(minutes=20),
                sport="basketball",
                status="live",
                status_source="feed",
            ),
        ]
    )
    await session.flush()

    picked = list((await session.execute(poll_window_query(frozen_now))).scalars())
    assert [row.home_team_name for row in picked] == ["كرة أ"]


# --- D7: which sports have matches (T009, research R5) ------------------------------------------


async def _sports_meta(client, frozen_now, **params) -> list[dict]:
    response = await client.get(
        "/v1/matches",
        params={"from": frozen_now.isoformat(), "to": (frozen_now + timedelta(hours=3)).isoformat(), **params},
    )
    assert response.status_code == 200, response.text
    return response.json()["meta"]["sports"]


async def test_meta_sports_counts_every_sport_whatever_sport_is_asked(public_client, session, frozen_now):
    session.add_all(
        [
            _match("كرة", frozen_now + timedelta(hours=1)),
            _match("سلة 1", frozen_now + timedelta(hours=1), sport="basketball"),
            _match("سلة 2", frozen_now + timedelta(hours=2), sport="basketball"),
            _match("يد", frozen_now + timedelta(hours=2), sport="handball"),
            # Outside the window: not counted.
            _match("طائرة", frozen_now + timedelta(hours=5), sport="volleyball"),
        ]
    )
    await session.flush()

    football_only = await _sports_meta(public_client, frozen_now)
    asked_basketball = await _sports_meta(public_client, frozen_now, sport="basketball")

    for sports in (football_only, asked_basketball):
        counts = {row["sport"]: row["count"] for row in sports}
        assert counts["basketball"] == 2
        assert counts["handball"] == 1
        assert counts["football"] >= 1
        assert "volleyball" not in counts
        assert "tennis" not in counts
        assert sports[0]["sport"] == "football"
    assert football_only == asked_basketball


async def test_meta_sports_lists_football_even_at_zero(public_client, session, frozen_now):
    # A window far from the fixture's matches, with one basketball match only.
    later = frozen_now + timedelta(days=400)
    session.add(_match("سلة", later + timedelta(hours=1), sport="basketball"))
    await session.flush()

    sports = await _sports_meta(public_client, later)
    assert sports == [{"sport": "football", "count": 0}, {"sport": "basketball", "count": 1}]

    response = await public_client.get(
        "/v1/matches", params={"from": later.isoformat(), "to": (later + timedelta(hours=3)).isoformat()}
    )
    assert response.json()["data"] == []
