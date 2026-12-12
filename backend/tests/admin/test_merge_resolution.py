"""After a merge, the importers resolve a duplicate's old name to the survivor (B1-R1-1, FR-033, research R6).

The merge turns each duplicate's name into a ``manual`` alias of the survivor. The resolvers in
``app/adapters/resolve.py`` (Lane B2's) read the importer's own source first, then fall back to ``manual``
aliases, so a name-based importer finds the survivor by the duplicate's old name.
"""

from __future__ import annotations

import uuid
from typing import Any

from app.adapters.resolve import resolve_channel, resolve_team
from app.db.models import Channel, Satellite, Team
from tests.admin.helpers import ADMIN


async def _merge(client, entity: str, survivor_id: int, duplicate_id: int) -> None:
    body = {"survivor_id": survivor_id, "duplicate_ids": [duplicate_id]}
    preview = await client.post(f"{ADMIN}/{entity}/merge/preview", json=body)
    assert preview.status_code == 200, preview.text
    commit = await client.post(f"{ADMIN}/{entity}/merge", json=body, headers={"If-Match": preview.headers["etag"]})
    assert commit.status_code == 200, commit.text


async def _resolve(session, resolver: Any, **kwargs: Any) -> int | None:
    """The resolver runs on the test's own connection, so it sees the merge made inside the test."""
    result = await session.run_sync(lambda sync_session: resolver(sync_session, **kwargs))
    return result.entity_id


async def test_a_merged_teams_old_name_resolves_to_the_survivor(editor_client, session):
    survivor = Team(name="فريق الحل الباقي")
    duplicate = Team(name="فريق الحل المكرر")
    session.add_all([survivor, duplicate])
    await session.flush()
    by_name = {"external_id": None, "name": duplicate.name, "source": "yallakora"}
    assert await _resolve(session, resolve_team, **by_name) == duplicate.id

    await _merge(editor_client, "teams", survivor.id, duplicate.id)

    assert await _resolve(session, resolve_team, **by_name) == survivor.id


async def test_a_merged_channels_old_name_resolves_to_the_survivor(editor_client, session):
    satellite = Satellite(
        slug=f"resolve-{uuid.uuid4().hex[:6]}", name_en="Resolve Sat", name_ar="قمر الحل", orbital_position=9.0
    )
    session.add(satellite)
    await session.flush()
    tuning = {"satellite_id": satellite.id, "polarization": "H", "symbol_rate": 27500, "access": "free"}
    survivor = Channel(kind="satellite", name="قناة الحل الباقية", frequency_mhz=11000, locked_fields=[], **tuning)
    duplicate = Channel(kind="satellite", name="قناة الحل المكررة", frequency_mhz=11010, locked_fields=[], **tuning)
    session.add_all([survivor, duplicate])
    await session.flush()
    by_name = {"name": duplicate.name, "source": "livesoccertv"}
    assert await _resolve(session, resolve_channel, **by_name) == duplicate.id

    await _merge(editor_client, "channels", survivor.id, duplicate.id)

    assert await _resolve(session, resolve_channel, **by_name) == survivor.id
