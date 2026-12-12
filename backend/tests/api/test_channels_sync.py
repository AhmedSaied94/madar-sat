"""``GET /v1/channels/sync``: the delta sync of dish carriages (T007, contracts/public-api.md, research R1, R2).

The cursor is keyed on ``channels.sync_xid``, the writing transaction's id. Every write in one test
shares the test transaction's id, and a snapshot's ``xmin`` includes it, so a test takes its base
cursor before its first write and reads every delta from that cursor. ``xmin`` is cluster-wide:
another session's open transaction can lower a real floor and make the sync repeat rows, which is
allowed. So that exact counts don't depend on other test runs, the base cursor's floor is set just
above every committed row (``_base``). The two tests that need real commits use a scratch database.
"""

from __future__ import annotations

import base64
import gzip
import json
from datetime import timedelta

import psycopg
import pytest
from alembic.config import Config
from sqlalchemy import select, update
from sqlalchemy.ext.asyncio import AsyncSession, create_async_engine

from alembic import command
from app.db.models import Channel, DatasetVersion, Satellite
from app.schemas import public as s
from app.services import channel_sync

SYNC = "/v1/channels/sync"
CONTRACT_FIELDS = {
    "id",
    "name",
    "display_name",
    "logo",
    "category",
    "satellite_id",
    "frequency",
    "frequency_note",
    "access",
    "provider",
    "package",
    "beam",
    "country",
    "frequency_changed_at",
}


# --- helpers ---------------------------------------------------------------------------------------


async def _sync(client, cursor: str | None = None, headers: dict[str, str] | None = None):
    params = {} if cursor is None else {"cursor": cursor}
    return await client.get(SYNC, params=params, headers=headers)


async def _pass(client, cursor: str | None = None) -> tuple[list[dict], list[int], str, int]:
    """Page until ``more`` is false; returns upserts, deleted ids, the stored cursor and the page count."""
    upserts: list[dict] = []
    deleted: list[int] = []
    pages = 0
    while True:
        response = await _sync(client, cursor)
        assert response.status_code == 200, response.text
        body = response.json()
        pages += 1
        upserts += body["data"]["upserts"]
        deleted += body["data"]["deleted_ids"]
        assert body["data"]["reset"] is False
        assert len(body["data"]["upserts"]) + len(body["data"]["deleted_ids"]) <= channel_sync.PAGE_SIZE
        cursor = body["meta"]["next_cursor"]
        if not body["meta"]["more"]:
            return upserts, deleted, cursor, pages


async def _live_carriage_ids(session) -> list[int]:
    rows = await session.execute(
        select(Channel.id)
        .where(Channel.satellite_id.is_not(None), Channel.deleted_at.is_(None), Channel.placeholder_source.is_(None))
        .order_by(Channel.id)
    )
    return [row[0] for row in rows]


async def _bump_channels(session) -> None:
    """What every channel writer does last (writer.CHANNEL_CHANGED, livesoccertv_links, the dispatcher)."""
    await session.execute(
        update(DatasetVersion).where(DatasetVersion.name == "channels").values(version=DatasetVersion.version + 1)
    )
    await session.flush()


def _decode(cursor: str) -> dict:
    return json.loads(base64.urlsafe_b64decode(cursor + "=" * (-len(cursor) % 4)))


def _forge(payload: dict) -> str:
    return base64.urlsafe_b64encode(json.dumps(payload, separators=(",", ":")).encode()).decode().rstrip("=")


async def _base(client, session) -> str:
    """A full sync's stored cursor, with its floor just above every committed row; before any write."""
    _, _, cursor, _ = await _pass(client)
    top = (await session.execute(select(Channel.sync_xid).order_by(Channel.sync_xid.desc()).limit(1))).scalar_one()
    payload = _decode(cursor)
    floor = max(payload["f"], top + 1)
    return _forge({**payload, "f": floor, "n": floor, "a": None})


async def _make_platform(session, name: str = "Sync Platform") -> Channel:
    channel = Channel(kind="platform", name=name, country="مصر", access="free")
    session.add(channel)
    await session.flush()
    return channel


async def _first_satellite_id(session) -> int:
    return (await session.execute(select(Satellite.id).order_by(Satellite.id).limit(1))).scalar_one()


# --- the first sync --------------------------------------------------------------------------------


async def test_a_first_sync_sends_every_live_carriage_once_across_pages(public_client, session, monkeypatch):
    satellite_id = await _first_satellite_id(session)
    terrestrial_sat = Satellite(slug="sync-dvb-t2", name_en="Sync DVB T2", name_ar="أرضي", kind="terrestrial")
    session.add(terrestrial_sat)
    await session.flush()
    terrestrial = Channel(
        kind="terrestrial",
        name="Sync Terrestrial",
        satellite_id=terrestrial_sat.id,
        access="free",
        frequency_note="UHF 32",
    )
    placeholder = Channel(
        kind="satellite",
        name="Sync Placeholder",
        satellite_id=satellite_id,
        access="free",
        placeholder_source="livesoccertv",
    )
    gone = Channel(kind="satellite", name="Sync Deleted", satellite_id=satellite_id, access="free")
    session.add_all([terrestrial, placeholder, gone])
    platform = await _make_platform(session)
    await session.flush()
    await session.execute(update(Channel).where(Channel.id == gone.id).values(deleted_at=Channel.created_at))
    await session.flush()
    expected = await _live_carriage_ids(session)
    monkeypatch.setattr(channel_sync, "PAGE_SIZE", 7)

    upserts, deleted, _cursor, pages = await _pass(public_client)

    ids = [row["id"] for row in upserts]
    assert sorted(ids) == expected
    assert len(ids) == len(set(ids))
    assert deleted == []
    assert pages == -(-len(expected) // 7)
    assert terrestrial.id in ids
    assert not {placeholder.id, gone.id, platform.id} & set(ids)


async def test_more_is_true_until_the_last_page(public_client, session, monkeypatch):
    monkeypatch.setattr(channel_sync, "PAGE_SIZE", 5)
    total = len(await _live_carriage_ids(session))

    flags = []
    cursor = None
    while True:
        body = (await _sync(public_client, cursor)).json()
        flags.append(body["meta"]["more"])
        cursor = body["meta"]["next_cursor"]
        if not body["meta"]["more"]:
            break

    assert flags[-1] is False
    assert all(flags[:-1])
    assert len(flags) >= total // 5


def test_the_page_size_is_the_contracts():
    assert channel_sync.PAGE_SIZE == s.SYNC_PAGE_SIZE == 500


async def test_a_sync_carriage_has_exactly_the_contracts_fields(public_client):
    assert set(s.SyncCarriage.model_fields) == CONTRACT_FIELDS

    body = (await _sync(public_client)).json()

    assert body["data"]["upserts"]
    for row in body["data"]["upserts"]:
        assert set(row) == CONTRACT_FIELDS
        assert isinstance(row["satellite_id"], int)
    assert set(body["meta"]) >= {"next_cursor", "more"}
    assert len(body["meta"]["next_cursor"]) <= s.SYNC_CURSOR_MAX


async def test_a_carriage_carries_what_s5_2_and_s6_need_offline(public_client, session):
    carriage = (
        await session.execute(
            select(Channel)
            .where(
                Channel.frequency_mhz.is_not(None), Channel.deleted_at.is_(None), Channel.placeholder_source.is_(None)
            )
            .order_by(Channel.id)
            .limit(1)
        )
    ).scalar_one()

    upserts, _, _, _ = await _pass(public_client)

    row = next(r for r in upserts if r["id"] == carriage.id)
    assert row["name"] == carriage.name
    assert row["satellite_id"] == carriage.satellite_id
    assert row["frequency"] == {"mhz": carriage.frequency_mhz, "pol": carriage.polarization, "sr": carriage.symbol_rate}
    assert row["access"] == carriage.access


# --- deltas ----------------------------------------------------------------------------------------


async def test_an_edit_and_a_soft_delete_give_one_upsert_and_one_deleted_id(public_client, session):
    base = await _base(public_client, session)
    edited, removed = (await _live_carriage_ids(session))[:2]
    await session.execute(update(Channel).where(Channel.id == edited).values(provider="Sync Provider"))
    await session.execute(update(Channel).where(Channel.id == removed).values(deleted_at=Channel.created_at))
    await _bump_channels(session)

    upserts, deleted, _, _ = await _pass(public_client, base)

    assert [row["id"] for row in upserts] == [edited]
    assert upserts[0]["provider"] == "Sync Provider"
    assert deleted == [removed]


async def test_an_edit_then_a_delete_is_only_a_deleted_id(public_client, session):
    base = await _base(public_client, session)
    target = (await _live_carriage_ids(session))[0]
    await session.execute(update(Channel).where(Channel.id == target).values(provider="Edited"))
    await session.execute(update(Channel).where(Channel.id == target).values(deleted_at=Channel.created_at))
    await _bump_channels(session)

    upserts, deleted, _, _ = await _pass(public_client, base)

    assert upserts == []
    assert deleted == [target]


async def test_a_deleted_row_restored_is_an_upsert(public_client, session):
    base = await _base(public_client, session)
    target = (await _live_carriage_ids(session))[0]
    await session.execute(update(Channel).where(Channel.id == target).values(deleted_at=Channel.created_at))
    await session.execute(update(Channel).where(Channel.id == target).values(deleted_at=None))
    await _bump_channels(session)

    upserts, deleted, _, _ = await _pass(public_client, base)

    assert [row["id"] for row in upserts] == [target]
    assert deleted == []


async def test_a_kind_change_to_platform_is_deleted_and_a_gained_satellite_is_an_upsert(public_client, session):
    base = await _base(public_client, session)
    platform = await _make_platform(session, "Sync Becomes Satellite")
    satellite_id = await _first_satellite_id(session)
    to_platform = (await _live_carriage_ids(session))[0]
    await session.execute(
        update(Channel)
        .where(Channel.id == to_platform)
        .values(
            kind="platform",
            satellite_id=None,
            frequency_mhz=None,
            polarization=None,
            symbol_rate=None,
            frequency_note=None,
            beam=None,
            country="مصر",
        )
    )
    await session.execute(
        update(Channel)
        .where(Channel.id == platform.id)
        .values(
            kind="satellite",
            satellite_id=satellite_id,
            country=None,
            frequency_mhz=11000,
            polarization="H",
            symbol_rate=27500,
        )
    )
    await _bump_channels(session)

    upserts, deleted, _, _ = await _pass(public_client, base)

    assert to_platform in deleted
    assert platform.id in [row["id"] for row in upserts]
    assert to_platform not in [row["id"] for row in upserts]


async def test_rows_sharing_one_transaction_id_cross_page_boundaries_without_a_gap(public_client, session, monkeypatch):
    base = await _base(public_client, session)
    targets = (await _live_carriage_ids(session))[:10]
    assert len(targets) > 3 * 2  # at least two page boundaries inside one transaction id
    await session.execute(update(Channel).where(Channel.id.in_(targets)).values(package="Sync Package"))
    await _bump_channels(session)
    monkeypatch.setattr(channel_sync, "PAGE_SIZE", 3)

    upserts, deleted, _, pages = await _pass(public_client, base)

    assert sorted(row["id"] for row in upserts) == sorted(targets)
    assert len(upserts) == len(targets)
    assert deleted == []
    assert pages == -(-len(targets) // 3)


async def test_an_unserved_column_change_sends_nothing(public_client, session):
    base = await _base(public_client, session)
    target = (await _live_carriage_ids(session))[0]
    await session.execute(update(Channel).where(Channel.id == target).values(sort_order=9999, show_in_match=True))
    await _bump_channels(session)

    upserts, deleted, cursor, _ = await _pass(public_client, base)

    assert upserts == [] and deleted == []
    assert cursor == base


# --- the up-to-date cursor, the ETag and sizes ---------------------------------------------------


async def test_an_up_to_date_cursor_comes_back_unchanged_and_its_etag_gives_304(public_client, session):
    cursor = await _base(public_client, session)

    first = await _sync(public_client, cursor)
    second = await _sync(public_client, cursor)
    not_modified = await _sync(public_client, cursor, headers={"If-None-Match": first.headers["etag"]})

    body = first.json()
    assert body["data"] == {"upserts": [], "deleted_ids": [], "reset": False}
    assert body["meta"]["next_cursor"] == cursor
    assert body["meta"]["more"] is False
    assert second.headers["etag"] == first.headers["etag"]
    assert not_modified.status_code == 304
    assert not_modified.content == b""


async def test_a_continuation_cursor_that_finds_nothing_ends_the_pass_at_its_floor(public_client):
    _, _, cursor, _ = await _pass(public_client)
    stored = _decode(cursor)
    beyond = _forge({**stored, "a": [stored["f"] + 10**9, 1], "n": stored["f"]})

    body = (await _sync(public_client, beyond)).json()

    assert body["data"]["upserts"] == [] and body["data"]["deleted_ids"] == []
    assert body["meta"]["more"] is False
    assert body["meta"]["next_cursor"] != beyond
    ended = _decode(body["meta"]["next_cursor"])
    assert ended["a"] is None
    assert ended["f"] == stored["f"]


async def test_one_changed_carriage_is_under_5_kb_and_an_empty_page_under_1_kb(public_client, session):
    base = await _base(public_client, session)
    # Measured before this test's write: the test transaction's own id holds every later floor down.
    empty = await _sync(public_client, base)
    target = (await _live_carriage_ids(session))[0]
    await session.execute(update(Channel).where(Channel.id == target).values(frequency_note="Sync size"))
    await _bump_channels(session)

    delta = await _sync(public_client, base)

    assert empty.json()["data"] == {"upserts": [], "deleted_ids": [], "reset": False}
    assert len(gzip.compress(empty.content)) < 1024
    assert len(delta.json()["data"]["upserts"]) == 1
    assert len(gzip.compress(delta.content)) < 5 * 1024


async def test_the_route_is_cached_and_carries_an_etag(public_client, redis_client):
    response = await _sync(public_client)

    assert response.status_code == 200
    assert response.headers["etag"].startswith('W/"')
    assert response.headers["cache-control"] == "no-cache"
    assert await redis_client.exists(f"rc:{response.headers['etag']}")


# --- old and bad cursors ---------------------------------------------------------------------------


async def test_an_old_cursor_still_decodes_and_gets_every_soft_delete_since_it(public_client, session):
    _, _, cursor, _ = await _pass(public_client)
    # A cursor stored long ago (31+ days) has a floor below every later write. There is no expiry:
    # soft-deleted rows are the tombstones and are kept (FR-012).
    old = _forge({**_decode(cursor), "f": 1, "n": 1, "a": None})
    removed = (await _live_carriage_ids(session))[:2]
    await session.execute(
        update(Channel).where(Channel.id.in_(removed)).values(deleted_at=Channel.created_at - timedelta(days=31))
    )
    await _bump_channels(session)

    upserts, deleted, _, _ = await _pass(public_client, old)

    assert set(removed) <= set(deleted)
    assert not set(removed) & {row["id"] for row in upserts}


@pytest.mark.parametrize(
    "cursor",
    [
        "not-a-cursor",
        "%%%",
        base64.urlsafe_b64encode(b"[1, 2]").decode(),
        base64.urlsafe_b64encode(b'{"v": 1}').decode(),
        "A" * 201,
        "",
    ],
    ids=["garbled", "symbols", "list", "missing-fields", "too-long", "empty"],
)
async def test_a_bad_cursor_is_sync_reset(public_client, cursor):
    response = await _sync(public_client, cursor)

    assert response.status_code == 400
    assert response.json()["error"]["code"] == "sync_reset"


async def test_a_cursor_of_an_old_version_is_sync_reset(public_client):
    _, _, cursor, _ = await _pass(public_client)
    payload = _decode(cursor)

    for bad in ({**payload, "v": "00000000"}, {**payload, "f": True}, {**payload, "f": -1}, {**payload, "a": [1]}):
        response = await _sync(public_client, _forge(bad))
        assert response.status_code == 400, bad
        assert response.json()["error"]["code"] == "sync_reset"


INT64_MAX = 2**63 - 1


@pytest.mark.parametrize(
    "change",
    [{"f": INT64_MAX + 1}, {"f": 2**70}, {"n": 2**70}, {"a": [2**70, 1]}, {"a": [1, 2**70]}, {"a": [1, INT64_MAX + 1]}],
    ids=["floor-past-int64", "floor-2^70", "start-2^70", "after-xid-2^70", "after-id-2^70", "after-id-past-int64"],
)
async def test_a_cursor_with_a_value_past_int64_is_sync_reset(public_client, change):
    """A forged cursor under the length cap can hold any JSON integer; one past bigint is a reset (B1-R1-7)."""
    _, _, cursor, _ = await _pass(public_client)

    response = await _sync(public_client, _forge({**_decode(cursor), **change}))

    assert response.status_code == 400, response.text
    assert response.json()["error"]["code"] == "sync_reset"


async def test_a_cursor_at_the_int64_edge_still_pages(public_client):
    """The cap is the column's own range: an ``after`` id of ``2**63 - 1`` binds as a bigint and pages to the end."""
    _, _, cursor, _ = await _pass(public_client)

    response = await _sync(public_client, _forge({**_decode(cursor), "f": 0, "a": [1, INT64_MAX]}))

    assert response.status_code == 200, response.text


def test_the_cursor_version_follows_the_media_host_and_the_contract(monkeypatch):
    from app.settings import get_settings

    before = channel_sync.cursor_version()
    monkeypatch.setattr(get_settings(), "media_base_url", "https://media.other.example")
    moved = channel_sync.cursor_version()
    monkeypatch.setattr(get_settings(), "contract_version", "9.9.9")
    bumped = channel_sync.cursor_version()

    assert len({before, moved, bumped}) == 3


# --- real commits: the snapshot floor (research R1) --------------------------------------------------


def _alembic(url: str) -> Config:
    cfg = Config("alembic.ini")
    cfg.set_main_option("sqlalchemy.url", url.replace("postgresql://", "postgresql+psycopg://").replace("%", "%%"))
    return cfg


def _seed(url: str, names: list[str]) -> list[int]:
    """Commits one satellite and one carriage per name, each in its own transaction."""
    ids = []
    with psycopg.connect(url, autocommit=True) as conn:
        conn.execute(
            "INSERT INTO satellites (slug, name_en, name_ar, orbital_position) "
            "VALUES ('nilesat', 'Nilesat', 'نايل سات', 7.0)"
        )
        for name in names:
            row = conn.execute(
                "INSERT INTO channels (kind, name, satellite_id, access) "
                "SELECT 'satellite', %s, id, 'free' FROM satellites RETURNING id",
                (name,),
            ).fetchone()
            ids.append(int(row[0]))
    return ids


@pytest.fixture
async def scratch(empty_database):
    """A migrated scratch database: ``(plain url, sync(cursor) -> SyncResult)``."""
    command.upgrade(_alembic(empty_database), "head")
    engine = create_async_engine(empty_database.replace("postgresql://", "postgresql+asyncpg://"))

    async def sync(cursor: str | None) -> channel_sync.SyncResult:
        async with AsyncSession(engine) as session:
            return await channel_sync.sync_page(session, cursor)

    try:
        yield empty_database, sync
    finally:
        await engine.dispose()


async def _drain(sync, cursor: str | None) -> tuple[dict[int, str | None], str]:
    """Every upsert of one pass as ``{id: provider}``, and the stored cursor."""
    rows: dict[int, str | None] = {}
    while True:
        result = await sync(cursor)
        rows.update({row.id: row.provider for row in result.page.upserts})
        cursor = result.next_cursor
        if not result.more:
            return rows, cursor


def _above_committed(url: str) -> str:
    """An up-to-date cursor whose floor is just above every committed row (see the module docstring)."""
    with psycopg.connect(url) as conn:
        top = int(conn.execute("SELECT max(sync_xid::text::bigint) FROM channels").fetchone()[0])
    return channel_sync.encode_cursor(channel_sync.Cursor(floor=top + 1, start=top + 1, after=None, full=False))


async def test_a_transaction_open_during_a_sync_and_committed_after_it_is_in_the_next(scratch):
    url, sync = scratch
    first, second = _seed(url, ["Long Import", "Quick Edit"])
    full, _ = await _drain(sync, None)
    assert set(full) == {first, second}
    base = _above_committed(url)

    long_import = psycopg.connect(url)
    try:
        # Started before the sync's last page, committed after it.
        long_import.execute("UPDATE channels SET provider = 'late' WHERE id = %s", (first,))
        with psycopg.connect(url, autocommit=True) as quick:
            quick.execute("UPDATE channels SET provider = 'quick' WHERE id = %s", (second,))

        seen, after_quick = await _drain(sync, base)
        assert seen == {second: "quick"}

        long_import.commit()
    finally:
        long_import.close()

    seen_next, _ = await _drain(sync, after_quick)
    assert seen_next.get(first) == "late"


async def test_the_floor_is_taken_at_a_passs_first_page_not_its_last(scratch, monkeypatch):
    url, sync = scratch
    a, b, c = _seed(url, ["A", "B", "C"])
    base = _above_committed(url)
    monkeypatch.setattr(channel_sync, "PAGE_SIZE", 1)

    long_import = psycopg.connect(url)
    try:
        long_import.execute("UPDATE channels SET provider = 'late' WHERE id = %s", (a,))
        with psycopg.connect(url, autocommit=True) as other:
            other.execute("UPDATE channels SET provider = 'b' WHERE id = %s", (b,))
            other.execute("UPDATE channels SET provider = 'c' WHERE id = %s", (c,))

        page_one = await sync(base)
        assert [row.id for row in page_one.page.upserts] == [b]
        assert page_one.more is True

        # Commits behind the pass's position, before its last page.
        long_import.commit()
    finally:
        long_import.close()

    last = await sync(page_one.next_cursor)
    assert [row.id for row in last.page.upserts] == [c]
    assert last.more is False

    seen_next, _ = await _drain(sync, last.next_cursor)
    assert seen_next.get(a) == "late"
