"""Channel merge: same kind and satellite only (T011, research R6, data-model "Channel")."""

from __future__ import annotations

import uuid
from datetime import date, timedelta

from sqlalchemy import func, select, text

from app.db.models import (
    Channel,
    ChannelAlias,
    ChannelFrequencyChange,
    Commentator,
    Device,
    DeviceFollow,
    Match,
    MatchChannel,
    MatchChannelChange,
    MergedEntity,
    NotificationOutbox,
    Satellite,
    UnresolvedName,
)
from app.domain.arabic import ar_normalize
from tests.admin.helpers import ADMIN, audit_rows, dataset_versions, if_match

PREVIEW = f"{ADMIN}/channels/merge/preview"
COMMIT = f"{ADMIN}/channels/merge"


async def _satellite(session, slug: str) -> Satellite:
    satellite = Satellite(slug=slug, name_en=f"Merge {slug}", name_ar=f"قمر {slug}", orbital_position=10.0)
    session.add(satellite)
    await session.flush()
    return satellite


async def _channel(session, name: str, satellite: Satellite | None, *, kind: str = "satellite", mhz: int = 11843):
    fields = (
        {"satellite_id": satellite.id, "frequency_mhz": mhz, "polarization": "H", "symbol_rate": 27500}
        if satellite is not None
        else {"country": "مصر"}
    )
    channel = Channel(kind=kind, name=name, access="free", locked_fields=[], **fields)
    session.add(channel)
    await session.flush()
    return channel


async def _match(session, kickoff, label: str) -> Match:
    match = Match(
        source="legacy",
        match_date=date(2026, 10, 28),
        kickoff_at=kickoff,
        competition_name="دوري",
        home_team_name=f"{label} أ",
        away_team_name=f"{label} ب",
        locked_fields=[],
    )
    session.add(match)
    await session.flush()
    return match


async def _commentator(session, name: str) -> Commentator:
    commentator = Commentator(name=name)
    session.add(commentator)
    await session.flush()
    return commentator


def _body(survivor: Channel, *duplicates: Channel) -> dict:
    return {"survivor_id": survivor.id, "duplicate_ids": [channel.id for channel in duplicates]}


def _history(channel: Channel, now) -> ChannelFrequencyChange:
    return ChannelFrequencyChange(
        channel_id=channel.id,
        old_frequency_mhz=11843,
        new_frequency_mhz=11900,
        old_polarization="H",
        new_polarization="V",
        old_symbol_rate=27500,
        new_symbol_rate=27500,
        source="admin",
        detected_at=now,
    )


async def _scene(session, now):
    satellite = await _satellite(session, f"merge-{uuid.uuid4().hex[:6]}")
    survivor = await _channel(session, "beIN SPORTS 1 HD", satellite)
    duplicate = await _channel(session, "Bein Sport 1", satellite, mhz=11900)
    first, second = await _commentator(session, "معلق الدمج 1"), await _commentator(session, "معلق الدمج 2")
    alone = await _match(session, now + timedelta(days=1), "وحيدة")
    shared = await _match(session, now + timedelta(days=2), "مشتركة")
    session.add_all(
        [
            MatchChannel(match_id=alone.id, channel_id=duplicate.id, source="livesoccertv", commentator_id=first.id),
            MatchChannel(match_id=shared.id, channel_id=survivor.id, source="legacy", is_hidden=False),
            MatchChannel(
                match_id=shared.id,
                channel_id=duplicate.id,
                source="livesoccertv",
                is_hidden=True,
                commentator_id=first.id,
                commentator2_id=second.id,
            ),
            MatchChannelChange(match_id=shared.id, channel_id=survivor.id, action="added", source="admin"),
            MatchChannelChange(match_id=shared.id, channel_id=duplicate.id, action="added", source="livesoccertv"),
            MatchChannelChange(match_id=alone.id, channel_id=duplicate.id, action="added", source="livesoccertv"),
            _history(duplicate, now),
            ChannelAlias(source="livesoccertv", alias_norm="bein sports 1 merge", channel_id=duplicate.id),
        ]
    )
    await session.flush()
    return satellite, survivor, duplicate, alone, shared, first, second


class TestChannelMerge:
    async def test_preview_counts_links_and_history_and_writes_nothing(self, editor_client, session, frozen_now):
        _sat, survivor, duplicate, alone, shared, *_ = await _scene(session, frozen_now)
        before = await dataset_versions(session)

        response = await editor_client.post(PREVIEW, json=_body(survivor, duplicate))

        assert response.status_code == 200, response.text
        data = response.json()["data"]
        assert [(m["id"], m["side"]) for m in data["matches"]] == [(alone.id, None), (shared.id, None)]
        assert data["counts"] == {
            "matches": 2,
            "follows": 0,
            "aliases_added": 1,
            "external_ids_moved": 0,
            "external_ids_dropped": 0,
            "links": 2,
            "frequency_changes": 1,
        }
        assert data["conflicts"] == []
        assert await dataset_versions(session) == before

    async def test_commit_moves_links_history_aliases_and_soft_deletes(self, editor_client, session, frozen_now):
        _sat, survivor, duplicate, alone, shared, first, second = await _scene(session, frozen_now)
        device = Device(install_id=uuid.uuid4(), token_hash=uuid.uuid4().hex * 2, platform="android")
        session.add(device)
        await session.flush()
        session.add(DeviceFollow(device_id=device.id, channel_id=duplicate.id))
        unresolved = UnresolvedName(
            source="livesoccertv",
            kind="channel",
            name="Bein 1",
            name_norm="bein 1",
            state="mapped",
            target_id=duplicate.id,
        )
        pending = NotificationOutbox(
            type="announcement",
            dedupe_key=f"announcement:{uuid.uuid4()}",
            payload={"title": "t", "body": "b"},
            audience={"kind": "channel", "channel_id": duplicate.id},
            due_at=frozen_now + timedelta(hours=1),
            status="pending",
        )
        session.add_all([unresolved, pending])
        await session.flush()
        kept_fields = (survivor.name, survivor.frequency_mhz, survivor.logo_asset_id, survivor.display_name)
        before = await dataset_versions(session)
        outbox_before = await session.scalar(select(func.count()).select_from(NotificationOutbox))
        etag = (await editor_client.post(PREVIEW, json=_body(survivor, duplicate))).headers["etag"]

        response = await editor_client.post(COMMIT, json=_body(survivor, duplicate), headers=if_match(etag))

        assert response.status_code == 200, response.text
        assert response.json()["data"]["merged_ids"] == [duplicate.id]

        links = {
            row.match_id: row
            for row in await session.scalars(
                select(MatchChannel)
                .where(MatchChannel.match_id.in_([alone.id, shared.id]))
                .execution_options(populate_existing=True)
            )
        }
        assert {(row.match_id, row.channel_id) for row in links.values()} == {
            (alone.id, survivor.id),
            (shared.id, survivor.id),
        }
        assert links[alone.id].commentator_id == first.id
        assert links[alone.id].source == "livesoccertv"
        merged_link = links[shared.id]
        assert (merged_link.commentator_id, merged_link.commentator2_id) == (first.id, second.id)
        assert merged_link.is_hidden is True
        assert merged_link.source == "legacy"

        changes = (
            await session.execute(
                select(MatchChannelChange.match_id, MatchChannelChange.channel_id, MatchChannelChange.source).where(
                    MatchChannelChange.match_id.in_([alone.id, shared.id])
                )
            )
        ).all()
        assert sorted(changes) == sorted([(shared.id, survivor.id, "admin"), (alone.id, survivor.id, "livesoccertv")])
        history = await session.scalars(
            select(ChannelFrequencyChange.channel_id).where(ChannelFrequencyChange.new_frequency_mhz == 11900)
        )
        assert set(history) == {survivor.id}
        aliases = set(
            (
                await session.execute(
                    select(ChannelAlias.source, ChannelAlias.alias_norm).where(ChannelAlias.channel_id == survivor.id)
                )
            ).all()
        )
        assert aliases == {("livesoccertv", "bein sports 1 merge"), ("manual", ar_normalize(duplicate.name))}
        follows = set(await session.scalars(select(DeviceFollow.channel_id).where(DeviceFollow.device_id == device.id)))
        assert follows == {survivor.id}
        await session.refresh(unresolved)
        await session.refresh(pending)
        assert unresolved.target_id == survivor.id
        assert pending.audience == {"kind": "channel", "channel_id": survivor.id}

        gone = await session.get(Channel, duplicate.id, populate_existing=True)
        assert gone.deleted_at == frozen_now
        kept = await session.get(Channel, survivor.id, populate_existing=True)
        assert (kept.name, kept.frequency_mhz, kept.logo_asset_id, kept.display_name) == kept_fields
        assert kept.deleted_at is None
        merged = await session.get(MergedEntity, ("channel", duplicate.id))
        assert (merged.survivor_id, merged.merged_by) == (survivor.id, editor_client.admin.id)

        audits = await audit_rows(session, "channels", survivor.id)
        assert [audit.action for audit in audits] == ["merge"]
        assert audits[0].diff["merged_ids"] == [duplicate.id]
        assert audits[0].diff["counts"]["links"] == 2
        assert audits[0].diff["links"] == {
            str(duplicate.id): {
                "moved": [alone.id],
                "joined": [
                    {
                        "match_id": shared.id,
                        "survivor_before": {"is_hidden": False, "commentator_id": None, "commentator2_id": None},
                        "duplicate": {"is_hidden": True, "commentator_id": first.id, "commentator2_id": second.id},
                    }
                ],
            }
        }
        rows = audits[0].diff["moved_rows"][str(duplicate.id)]
        assert rows["aliases"] == [["livesoccertv", "bein sports 1 merge"]]
        assert len(rows["frequency_changes"]) == 1
        assert audits[0].diff["aliases_added"] == [ar_normalize(duplicate.name)]

        after = await dataset_versions(session)
        for name in ("channels", "satellites", "matches"):
            assert after[name] == before[name] + 1, name
        assert after["teams"] == before["teams"]
        # No `channels_updated` (or any other) push: the merge writes rows directly (research R6).
        assert await session.scalar(select(func.count()).select_from(NotificationOutbox)) == outbox_before

    async def test_the_duplicate_is_written_by_this_transaction_for_the_sync(self, editor_client, session, frozen_now):
        _sat, survivor, duplicate, *_ = await _scene(session, frozen_now)
        etag = (await editor_client.post(PREVIEW, json=_body(survivor, duplicate))).headers["etag"]

        await editor_client.post(COMMIT, json=_body(survivor, duplicate), headers=if_match(etag))

        row = (
            await session.execute(
                text("SELECT deleted_at IS NOT NULL, sync_xid = pg_current_xact_id() FROM channels WHERE id = :id"),
                {"id": duplicate.id},
            )
        ).one()
        assert tuple(row) == (True, True)

    async def test_the_merged_duplicate_is_in_the_next_syncs_deleted_ids(
        self, editor_client, public_client, session, frozen_now
    ):
        _sat, survivor, duplicate, *_ = await _scene(session, frozen_now)
        cursor = None
        while True:
            page = await public_client.get("/v1/channels/sync", params={"cursor": cursor} if cursor else None)
            assert page.status_code == 200, page.text
            cursor = page.json()["meta"]["next_cursor"]
            if not page.json()["meta"]["more"]:
                break
        etag = (await editor_client.post(PREVIEW, json=_body(survivor, duplicate))).headers["etag"]
        await editor_client.post(COMMIT, json=_body(survivor, duplicate), headers=if_match(etag))

        deleted: list[int] = []
        while True:
            page = await public_client.get("/v1/channels/sync", params={"cursor": cursor})
            assert page.status_code == 200, page.text
            deleted += page.json()["data"]["deleted_ids"]
            cursor = page.json()["meta"]["next_cursor"]
            if not page.json()["meta"]["more"]:
                break
        assert duplicate.id in deleted

    async def test_a_platform_survivor_and_satellite_duplicate_are_not_duplicates(self, editor_client, session):
        satellite = await _satellite(session, f"merge-{uuid.uuid4().hex[:6]}")
        other = await _satellite(session, f"merge-{uuid.uuid4().hex[:6]}")
        carriage = await _channel(session, "قناة الدمج", satellite)
        elsewhere = await _channel(session, "قناة الدمج", other)
        platform = await _channel(session, "قناة الدمج", None, kind="platform")

        for body in (_body(carriage, elsewhere), _body(carriage, platform)):
            for path in (PREVIEW, COMMIT):
                response = await editor_client.post(path, json=body, headers=if_match('"x"'))
                assert response.status_code == 409, response.text
                assert response.json()["error"]["code"] == "merge_not_duplicates"

    async def test_a_soft_deleted_channel_is_not_found(self, editor_client, session, frozen_now):
        satellite = await _satellite(session, f"merge-{uuid.uuid4().hex[:6]}")
        live = await _channel(session, "قناة حية", satellite)
        deleted = await _channel(session, "قناة محذوفة", satellite, mhz=11900)
        deleted.deleted_at = frozen_now
        await session.flush()

        response = await editor_client.post(PREVIEW, json=_body(live, deleted))

        assert response.status_code == 404
        assert response.json()["meta"]["ids"] == [deleted.id]

    async def test_a_placeholder_merges_into_a_real_channel(self, editor_client, session):
        placeholder = Channel(
            kind="platform", name="Placeholder TV", placeholder_source="livesoccertv", locked_fields=[]
        )
        platform = await _channel(session, "منصة حقيقية", None, kind="platform")
        session.add(placeholder)
        await session.flush()
        etag = (await editor_client.post(PREVIEW, json=_body(platform, placeholder))).headers["etag"]

        response = await editor_client.post(COMMIT, json=_body(platform, placeholder), headers=if_match(etag))

        assert response.status_code == 200, response.text
        assert (await session.get(Channel, placeholder.id, populate_existing=True)).deleted_at is not None

    async def test_a_stale_survivor_is_named(self, editor_client, session, frozen_now):
        _sat, survivor, duplicate, *_ = await _scene(session, frozen_now)
        etag = (await editor_client.post(PREVIEW, json=_body(survivor, duplicate))).headers["etag"]
        current = await editor_client.get(f"{ADMIN}/channels/{survivor.id}")
        await editor_client.patch(
            f"{ADMIN}/channels/{survivor.id}", json={"provider": "beIN"}, headers=if_match(current.headers["etag"])
        )

        response = await editor_client.post(COMMIT, json=_body(survivor, duplicate), headers=if_match(etag))

        assert response.status_code == 409
        assert response.json()["meta"]["stale_ids"] == [survivor.id]
