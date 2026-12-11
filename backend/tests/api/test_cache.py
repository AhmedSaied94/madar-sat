"""The response cache: hit, version invalidation, size cap, fail-open and 304 (T022)."""

from __future__ import annotations

from sqlalchemy import update

from app.api import cache
from app.db.models import DatasetVersion, Satellite
from app.settings import get_settings


async def test_a_second_identical_read_is_served_from_the_etag_key(public_client, redis_client, monkeypatch):
    first = await public_client.get("/v1/satellites")
    assert first.status_code == 200
    etag = first.headers["etag"]
    assert await redis_client.exists(f"rc:{etag}")

    # The route's query must not run on a hit: make it explode if it does.
    async def boom(*args, **kwargs):
        raise AssertionError("the database query ran on a cache hit")

    monkeypatch.setattr("app.services.satellites.list_satellites", boom)
    second = await public_client.get("/v1/satellites")

    assert second.status_code == 200
    assert second.json() == first.json()


async def test_bumping_a_dataset_the_route_reads_misses_and_returns_the_new_data(public_client, session, redis_client):
    first = await public_client.get("/v1/satellites")
    old_etag = first.headers["etag"]
    assert await redis_client.exists(f"rc:{old_etag}")

    satellite = Satellite(slug="cache-test-sat", name_en="Cache", name_ar="كاش", kind="satellite", orbital_position=1.0)
    session.add(satellite)
    await session.flush()
    await session.execute(update(DatasetVersion).values(version=DatasetVersion.version + 1))

    second = await public_client.get("/v1/satellites")

    assert second.status_code == 200
    assert second.headers["etag"] != old_etag
    assert "cache-test-sat" in second.text


async def test_bumping_an_unrelated_dataset_still_hits(public_client, session, redis_client, monkeypatch):
    first = await public_client.get("/v1/satellites")
    await session.execute(update(DatasetVersion).where(DatasetVersion.name == "rights_holders").values(version=99))

    async def boom(*args, **kwargs):
        raise AssertionError("the database query ran on a cache hit")

    monkeypatch.setattr("app.services.satellites.list_satellites", boom)
    second = await public_client.get("/v1/satellites")

    assert second.status_code == 200
    assert second.headers["etag"] == first.headers["etag"]


async def test_a_body_over_the_cap_is_not_stored(public_client, redis_client, monkeypatch):
    monkeypatch.setattr(get_settings(), "response_cache_max_bytes", 10)

    response = await public_client.get("/v1/satellites")

    assert response.status_code == 200
    assert not await redis_client.exists(f"rc:{response.headers['etag']}")


async def test_redis_down_still_serves_from_the_database(public_client, monkeypatch):
    def broken():
        raise ConnectionError("redis is down")

    monkeypatch.setattr(cache, "_client", broken)

    response = await public_client.get("/v1/satellites")

    assert response.status_code == 200
    assert response.json()["success"] is True


async def test_device_responses_are_never_cached(device_client, redis_client):
    response = await device_client.put("/v1/devices/me", json={"app_version": "0.5.0"})

    assert response.status_code == 200
    assert response.headers["cache-control"] == "no-store"
    assert "etag" not in response.headers
    assert [key async for key in redis_client.scan_iter(match="rc:*")] == []


async def test_a_matching_if_none_match_is_still_a_304(public_client):
    first = await public_client.get("/v1/satellites")
    etag = first.headers["etag"]

    response = await public_client.get("/v1/satellites", headers={"If-None-Match": etag})

    assert response.status_code == 304
    assert response.headers["etag"] == etag


def test_the_ttls_follow_the_system_design():
    assert cache.ttl_for("matches") == 60
    assert cache.ttl_for("match_detail") == 15
    assert cache.ttl_for("channel") == 300
    assert cache.ttl_for("competitions") == 3600
    assert cache.ttl_for("admin_sources") is None


def test_the_d7_routes_have_their_ttls():
    assert cache.ttl_for("commentator_detail") == 300
    assert cache.ttl_for("channels_sync") == 300
    assert cache.ttl_for("search") == 300


def _public_etag_route_ids() -> dict[str, str]:
    """``{path: route id}`` for every public route that computes an ETag."""
    from fastapi.dependencies.models import Dependant
    from fastapi.routing import APIRoute, iter_route_contexts

    from app.api.deps import ETag
    from app.public import app

    def walk(dependant: Dependant):
        for sub in dependant.dependencies:
            yield sub.call
            yield from walk(sub)

    found = {}
    for context in iter_route_contexts(app.routes):
        if isinstance(context.original_route, APIRoute):
            for call in walk(context.dependant):
                if isinstance(call, ETag):
                    found[context.path_format] = call.route_id
    return found


def test_every_public_route_with_an_etag_is_stored_in_redis():
    """R10 item 1: a route id ``TTL_S`` doesn't know is never stored, and nothing said so."""
    found = _public_etag_route_ids()

    assert found["/v1/commentators/{commentator_id}"] == "commentator_detail"
    assert {path: route_id for path, route_id in found.items() if cache.ttl_for(route_id) is None} == {}


# --- D7: the cache review (T027, research R10) ---------------------------------------------------


def _first_id(sync_session_sql: str) -> int:
    from sqlalchemy import text

    from app.db.session import SyncSession

    with SyncSession() as s:
        value = s.execute(text(sync_session_sql)).scalar_one()  # constant SQL below, never input
    assert value is not None
    return int(value)


async def _bump(session, name: str) -> None:
    await session.execute(
        update(DatasetVersion).where(DatasetVersion.name == name).values(version=DatasetVersion.version + 1)
    )
    await session.flush()


async def test_a_commentator_is_served_from_redis_on_the_second_read(public_client, redis_client, monkeypatch):
    commentator_id = _first_id("SELECT min(id) FROM commentators")
    first = await public_client.get(f"/v1/commentators/{commentator_id}")
    assert first.status_code == 200, first.text
    assert await redis_client.exists(f"rc:{first.headers['etag']}")

    async def boom(*args, **kwargs):
        raise AssertionError("the database query ran on a cache hit")

    monkeypatch.setattr("app.services.commentators.get_commentator", boom)
    second = await public_client.get(f"/v1/commentators/{commentator_id}")

    assert second.status_code == 200
    assert second.json() == first.json()


# (path template, SQL for an id to fill it, datasets whose bump must change the ETag, one that must not)
ROUTE_DATASETS = [
    (
        "/v1/competitions/{id}",
        "SELECT min(id) FROM competitions",
        ("competitions", "rights_holders", "matches", "teams", "channels", "commentators", "satellites"),
        "sources",
    ),
    (
        "/v1/channels/{id}",
        "SELECT min(id) FROM channels WHERE deleted_at IS NULL AND placeholder_source IS NULL",
        ("channels", "satellites", "matches", "competitions", "teams", "commentators"),
        "rights_holders",
    ),
    (
        "/v1/commentators/{id}",
        "SELECT min(id) FROM commentators",
        ("commentators", "matches", "channels", "satellites", "competitions", "teams"),
        "rights_holders",
    ),
    ("/v1/channels/sync", None, ("channels",), "teams"),
    ("/v1/search?q=الاهلي", None, ("teams", "competitions", "channels", "commentators", "satellites"), "matches"),
]


async def test_each_route_reads_exactly_the_datasets_it_shows(public_client, session, monkeypatch):
    # Freeze the 60 s bucket so two reads in one test always share it.
    monkeypatch.setattr("app.api.etag._time.time", lambda: 1_800_000_000.0)
    for template, id_sql, datasets, unrelated in ROUTE_DATASETS:
        path = template if id_sql is None else template.format(id=_first_id(id_sql))
        before = (await public_client.get(path)).headers["etag"]
        await _bump(session, unrelated)
        assert (await public_client.get(path)).headers["etag"] == before, (path, unrelated)
        for name in datasets:
            await _bump(session, name)
            after = (await public_client.get(path)).headers["etag"]
            assert after != before, (path, name)
            before = after


async def test_the_sync_key_includes_the_cursor(public_client):
    first = await public_client.get("/v1/channels/sync")
    assert first.status_code == 200, first.text
    cursor = first.json()["meta"]["next_cursor"]

    with_cursor = await public_client.get("/v1/channels/sync", params={"cursor": cursor})

    assert with_cursor.status_code == 200
    assert with_cursor.headers["etag"] != first.headers["etag"]


async def test_search_variants_share_one_cache_entry(public_client):
    plain = await public_client.get("/v1/search", params={"q": "الاهلي"})
    variant = await public_client.get("/v1/search", params={"q": "الأهلي"})

    assert plain.status_code == variant.status_code == 200
    assert plain.headers["etag"] == variant.headers["etag"]


# --- D7: a merge reaches every route that shows the merged entity (T027, spec scenario 9) ---------


async def _merge(client, entity: str, survivor_id: int, duplicate_id: int) -> None:
    body = {"survivor_id": survivor_id, "duplicate_ids": [duplicate_id]}
    preview = await client.post(f"/admin/api/{entity}/merge/preview", json=body)
    assert preview.status_code == 200, preview.text
    commit = await client.post(f"/admin/api/{entity}/merge", json=body, headers={"If-Match": preview.headers["etag"]})
    assert commit.status_code == 200, commit.text


async def _etags(client, paths: list[str]) -> dict[str, str]:
    tags = {}
    for path in paths:
        response = await client.get(path)
        assert response.status_code == 200, (path, response.text)
        tags[path] = response.headers["etag"]
    return tags


async def test_a_team_merge_changes_every_route_that_shows_a_team(
    public_client, editor_client, session, frozen_now, monkeypatch
):
    from datetime import timedelta

    from app.db.models import Competition, Match, Team

    monkeypatch.setattr("app.api.etag._time.time", lambda: 1_800_000_000.0)
    competition = Competition(name="بطولة الدمج")
    survivor = Team(name="فريق الدمج")
    duplicate = Team(name="فريق الدمج المكرر")
    session.add_all([competition, survivor, duplicate])
    await session.flush()
    match = Match(
        source="manual",
        match_date=frozen_now.date(),
        kickoff_at=frozen_now + timedelta(hours=1),
        competition_id=competition.id,
        competition_name=competition.name,
        home_team_id=duplicate.id,
        home_team_name=duplicate.name,
        away_team_name="ضيف",
        locked_fields=[],
    )
    session.add(match)
    await session.flush()
    window = f"from={frozen_now.isoformat()}&to={(frozen_now + timedelta(hours=3)).isoformat()}".replace("+", "%2B")
    paths = [
        f"/v1/teams/{survivor.id}",
        "/v1/teams?q=فريق",
        f"/v1/matches?{window}",
        f"/v1/matches/{match.id}",
        f"/v1/competitions/{competition.id}",
        "/v1/search?q=فريق الدمج",
        "/v1/live",
    ]
    before = await _etags(public_client, paths)

    await _merge(editor_client, "teams", survivor.id, duplicate.id)

    after = await _etags(public_client, paths)
    assert [path for path in paths if after[path] == before[path]] == []


async def test_a_channel_merge_changes_every_route_that_shows_a_channel(
    public_client, editor_client, session, frozen_now, monkeypatch
):
    from datetime import timedelta

    from app.db.models import Channel, Match, MatchChannel, Satellite

    monkeypatch.setattr("app.api.etag._time.time", lambda: 1_800_000_000.0)
    satellite = Satellite(slug="merge-cache-sat", name_en="Merge Sat", name_ar="قمر الدمج", orbital_position=3.0)
    session.add(satellite)
    await session.flush()
    tuning = {"frequency_mhz": 11000, "polarization": "H", "symbol_rate": 27500}
    survivor = Channel(kind="satellite", name="قناة الدمج", satellite_id=satellite.id, access="free", **tuning)
    duplicate = Channel(
        kind="satellite",
        name="قناة الدمج 2",
        satellite_id=satellite.id,
        access="free",
        **{**tuning, "frequency_mhz": 11010},
    )
    session.add_all([survivor, duplicate])
    await session.flush()
    match = Match(
        source="manual",
        match_date=frozen_now.date(),
        kickoff_at=frozen_now + timedelta(hours=1),
        competition_name="بطولة القناة",
        home_team_name="مضيف",
        away_team_name="ضيف",
        locked_fields=[],
    )
    session.add(match)
    await session.flush()
    session.add(MatchChannel(match_id=match.id, channel_id=duplicate.id, source="manual"))
    await session.flush()
    window = f"from={frozen_now.isoformat()}&to={(frozen_now + timedelta(hours=3)).isoformat()}".replace("+", "%2B")
    paths = [
        f"/v1/channels/{survivor.id}",
        "/v1/satellites",
        f"/v1/satellites/{satellite.id}/channels",
        "/v1/channels/sync",
        "/v1/search?q=قناة الدمج",
        f"/v1/matches?{window}",
        f"/v1/matches/{match.id}",
    ]
    before = await _etags(public_client, paths)

    await _merge(editor_client, "channels", survivor.id, duplicate.id)

    after = await _etags(public_client, paths)
    assert [path for path in paths if after[path] == before[path]] == []
