"""Team merge: preview and commit (T010, research R6, data-model "Team", contracts/admin-api.md "Merges")."""

from __future__ import annotations

import uuid
from datetime import date, timedelta

import pytest
from sqlalchemy import func, select

from app.db.models import (
    AuditLog,
    Competition,
    Device,
    DeviceFollow,
    LivesoccertvTeam,
    Match,
    MergedEntity,
    NotificationOutbox,
    Team,
    TeamAlias,
    TeamCompetition,
    TeamExternalId,
    UnresolvedName,
)
from app.domain.arabic import ar_normalize
from tests.admin.helpers import ADMIN, audit_rows, dataset_versions, if_match

PREVIEW = f"{ADMIN}/teams/merge/preview"
COMMIT = f"{ADMIN}/teams/merge"


async def _team(session, name: str, **extra) -> Team:
    team = Team(name=name, **extra)
    session.add(team)
    await session.flush()
    return team


async def _competition(session, name: str) -> Competition:
    competition = Competition(name=name)
    session.add(competition)
    await session.flush()
    return competition


async def _match(session, home: Team | None, away: Team | None, kickoff, *, locked=None) -> Match:
    match = Match(
        source="legacy",
        match_date=date(2026, 10, 28),
        kickoff_at=kickoff,
        competition_name="دوري الدمج",
        home_team_id=home.id if home else None,
        home_team_name=home.name if home else "فريق",
        away_team_id=away.id if away else None,
        away_team_name=away.name if away else "فريق",
        locked_fields=locked or [],
    )
    session.add(match)
    await session.flush()
    return match


async def _device(session) -> Device:
    device = Device(install_id=uuid.uuid4(), token_hash=uuid.uuid4().hex * 2, platform="android")
    session.add(device)
    await session.flush()
    return device


async def _follow(session, device: Device, team: Team) -> None:
    session.add(DeviceFollow(device_id=device.id, team_id=team.id))
    await session.flush()


def _body(survivor: Team, *duplicates: Team) -> dict:
    return {"survivor_id": survivor.id, "duplicate_ids": [team.id for team in duplicates]}


async def _outbox_count(session) -> int:
    return int(await session.scalar(select(func.count()).select_from(NotificationOutbox)))


async def _pair(session, frozen_now):
    """A survivor and one duplicate with every kind of reference the merge moves."""
    survivor = await _team(session, "الأهلي دمج")
    duplicate = await _team(session, "الاهلي المصري دمج")
    rival = await _team(session, "الزمالك دمج")
    shared = await _competition(session, "دوري الدمج المشترك")
    own = await _competition(session, "كأس الدمج")
    session.add_all(
        [
            TeamCompetition(team_id=survivor.id, competition_id=shared.id),
            TeamCompetition(team_id=duplicate.id, competition_id=shared.id),
            TeamCompetition(team_id=duplicate.id, competition_id=own.id),
            TeamExternalId(source="ysscores", external_id="merge-s-1", team_id=survivor.id),
            TeamExternalId(source="ysscores", external_id="merge-d-1", team_id=duplicate.id),
            TeamExternalId(source="yallakora", external_id="merge-d-2", team_id=duplicate.id),
            TeamAlias(source="yallakora", alias_norm="al ahly merge", team_id=duplicate.id),
            LivesoccertvTeam(ar_name="الاهلي", en_name="Al Ahly", slug="al-ahly-merge", team_id=duplicate.id),
        ]
    )
    await session.flush()
    home = await _match(session, duplicate, rival, frozen_now + timedelta(days=1), locked=["kickoff_at"])
    away = await _match(session, rival, duplicate, frozen_now + timedelta(days=2))
    return survivor, duplicate, rival, home, away, own, shared


class TestPreview:
    async def test_lists_what_moves_and_writes_nothing(self, editor_client, session, frozen_now):
        survivor, duplicate, _rival, home, away, *_ = await _pair(session, frozen_now)
        both, only = await _device(session), await _device(session)
        await _follow(session, both, survivor)
        await _follow(session, both, duplicate)
        await _follow(session, only, duplicate)
        before = await dataset_versions(session)

        response = await editor_client.post(PREVIEW, json=_body(survivor, duplicate))

        assert response.status_code == 200, response.text
        data = response.json()["data"]
        assert data["survivor"] == {"id": survivor.id, "name": survivor.name, "logo": None}
        assert data["duplicates"] == [{"id": duplicate.id, "name": duplicate.name, "logo": None}]
        assert [(m["id"], m["side"]) for m in data["matches"]] == [(home.id, "home"), (away.id, "away")]
        assert data["matches"][0]["home"] == duplicate.name
        assert data["counts"] == {
            "matches": 2,
            "follows": 2,
            "aliases_added": 1,
            "external_ids_moved": 1,
            "external_ids_dropped": 1,
            "links": 0,
            "frequency_changes": 0,
        }
        assert data["dropped_external_ids"] == [{"source": "ysscores", "external_id": "merge-d-1"}]
        assert data["conflicts"] == []
        assert response.headers["etag"].startswith('"')

        assert await dataset_versions(session) == before
        assert await audit_rows(session, "teams", survivor.id) == []
        assert await session.get(Team, duplicate.id, populate_existing=True) is not None

    async def test_the_etag_is_stable_until_an_entity_changes(self, editor_client, session, frozen_now):
        survivor, duplicate, *_ = await _pair(session, frozen_now)
        first = await editor_client.post(PREVIEW, json=_body(survivor, duplicate))
        again = await editor_client.post(PREVIEW, json=_body(survivor, duplicate))
        assert first.headers["etag"] == again.headers["etag"]

        team = await editor_client.get(f"{ADMIN}/teams/{duplicate.id}")
        await editor_client.patch(
            f"{ADMIN}/teams/{duplicate.id}", json={"stadium": "استاد جديد"}, headers=if_match(team.headers["etag"])
        )
        changed = await editor_client.post(PREVIEW, json=_body(survivor, duplicate))
        assert changed.headers["etag"] != first.headers["etag"]

    async def test_a_self_match_is_a_conflict_and_still_200(self, editor_client, session, frozen_now):
        survivor, duplicate, *_ = await _pair(session, frozen_now)
        derby = await _match(session, survivor, duplicate, frozen_now + timedelta(days=3))

        response = await editor_client.post(PREVIEW, json=_body(survivor, duplicate))

        assert response.status_code == 200
        assert response.json()["data"]["conflicts"] == [{"code": "merge_self_match", "match_id": derby.id}]

    async def test_two_duplicates_facing_each_other_is_a_conflict(self, editor_client, session, frozen_now):
        survivor = await _team(session, "فريق الأصل")
        first, second = await _team(session, "فريق نسخة 1"), await _team(session, "فريق نسخة 2")
        derby = await _match(session, first, second, frozen_now + timedelta(days=1))

        response = await editor_client.post(PREVIEW, json=_body(survivor, first, second))

        assert response.json()["data"]["conflicts"] == [{"code": "merge_self_match", "match_id": derby.id}]

    async def test_matches_are_capped_at_200_and_counted_exactly(self, editor_client, session, frozen_now):
        survivor, duplicate = await _team(session, "فريق كبير"), await _team(session, "فريق كبير نسخة")
        rival = await _team(session, "منافس")
        session.add_all(
            Match(
                source="legacy",
                match_date=date(2026, 10, 28),
                kickoff_at=frozen_now + timedelta(hours=index),
                competition_name="دوري",
                home_team_id=duplicate.id,
                home_team_name=duplicate.name,
                away_team_id=rival.id,
                away_team_name=rival.name,
                locked_fields=[],
            )
            for index in range(201)
        )
        await session.flush()

        data = (await editor_client.post(PREVIEW, json=_body(survivor, duplicate))).json()["data"]

        assert len(data["matches"]) == 200
        assert data["counts"]["matches"] == 201


class TestCommit:
    async def test_moves_every_reference_and_deletes_the_duplicate(self, editor_client, session, frozen_now):
        survivor, duplicate, rival, home, away, own, shared = await _pair(session, frozen_now)
        both, only = await _device(session), await _device(session)
        await _follow(session, both, survivor)
        await _follow(session, both, duplicate)
        await _follow(session, only, duplicate)
        unresolved = UnresolvedName(
            source="yallakora", kind="team", name="Al Ahly", name_norm="al ahly", state="mapped", target_id=duplicate.id
        )
        pending = NotificationOutbox(
            type="announcement",
            dedupe_key=f"announcement:{uuid.uuid4()}",
            payload={"title": "t", "body": "b"},
            audience={"kind": "team", "team_id": duplicate.id},
            due_at=frozen_now + timedelta(hours=1),
            status="pending",
        )
        sent = NotificationOutbox(
            type="announcement",
            dedupe_key=f"announcement:{uuid.uuid4()}",
            payload={"title": "t", "body": "b"},
            audience={"kind": "team", "team_id": duplicate.id},
            due_at=frozen_now - timedelta(hours=1),
            status="sent",
        )
        session.add_all([unresolved, pending, sent])
        await session.flush()
        survivor_state = (survivor.name, survivor.country, survivor.logo_asset_id, survivor.stadium)
        before = await dataset_versions(session)
        outbox_before = await _outbox_count(session)
        etag = (await editor_client.post(PREVIEW, json=_body(survivor, duplicate))).headers["etag"]

        response = await editor_client.post(COMMIT, json=_body(survivor, duplicate), headers=if_match(etag))

        assert response.status_code == 200, response.text
        data = response.json()["data"]
        assert data["survivor_id"] == survivor.id
        assert data["merged_ids"] == [duplicate.id]
        assert data["counts"]["matches"] == 2
        assert data["counts"]["follows"] == 2

        moved_home = await session.get(Match, home.id, populate_existing=True)
        moved_away = await session.get(Match, away.id, populate_existing=True)
        assert (moved_home.home_team_id, moved_home.away_team_id) == (survivor.id, rival.id)
        assert (moved_away.home_team_id, moved_away.away_team_id) == (rival.id, survivor.id)
        assert moved_home.locked_fields == ["kickoff_at"]
        assert moved_away.locked_fields == []

        external = (
            await session.execute(select(TeamExternalId.source, TeamExternalId.external_id, TeamExternalId.team_id))
        ).all()
        external = {(src, ext): team for src, ext, team in external if ext.startswith("merge-")}
        assert external == {("ysscores", "merge-s-1"): survivor.id, ("yallakora", "merge-d-2"): survivor.id}

        competitions = set(
            await session.scalars(select(TeamCompetition.competition_id).where(TeamCompetition.team_id == survivor.id))
        )
        assert competitions == {shared.id, own.id}

        lstv = await session.scalar(
            select(LivesoccertvTeam.team_id)
            .where(LivesoccertvTeam.slug == "al-ahly-merge")
            .execution_options(populate_existing=True)
        )
        assert lstv == survivor.id

        aliases = set(
            (
                await session.execute(
                    select(TeamAlias.source, TeamAlias.alias_norm, TeamAlias.competition_norm).where(
                        TeamAlias.team_id == survivor.id
                    )
                )
            ).all()
        )
        assert aliases == {("yallakora", "al ahly merge", ""), ("manual", ar_normalize(duplicate.name), "")}
        manual = await session.scalar(
            select(TeamAlias).where(TeamAlias.source == "manual", TeamAlias.alias_norm == ar_normalize(duplicate.name))
        )
        assert manual.created_by == editor_client.admin.id

        follows = (
            await session.execute(
                select(DeviceFollow.device_id, DeviceFollow.team_id).where(
                    DeviceFollow.device_id.in_([both.id, only.id])
                )
            )
        ).all()
        assert sorted(follows) == sorted([(both.id, survivor.id), (only.id, survivor.id)])

        await session.refresh(unresolved)
        await session.refresh(pending)
        await session.refresh(sent)
        assert unresolved.target_id == survivor.id
        assert pending.audience == {"kind": "team", "team_id": survivor.id}
        assert sent.audience == {"kind": "team", "team_id": duplicate.id}

        merged = (await session.scalars(select(MergedEntity).where(MergedEntity.old_id == duplicate.id))).all()
        assert [(m.entity, m.survivor_id, m.merged_by) for m in merged] == [
            ("team", survivor.id, editor_client.admin.id)
        ]
        assert await session.get(Team, duplicate.id, populate_existing=True) is None
        kept = await session.get(Team, survivor.id, populate_existing=True)
        assert (kept.name, kept.country, kept.logo_asset_id, kept.stadium) == survivor_state

        audits = await audit_rows(session, "teams", survivor.id)
        assert len(audits) == 1
        audit = audits[0]
        assert (audit.action, audit.admin_user_id) == ("merge", editor_client.admin.id)
        assert audit.diff["merged_ids"] == [duplicate.id]
        assert audit.diff["counts"] == data["counts"]
        assert audit.diff["matches"] == {str(duplicate.id): {"home": [home.id], "away": [away.id]}}
        assert audit.diff["external_ids"] == {
            "moved": [{"source": "yallakora", "external_id": "merge-d-2", "from": duplicate.id}],
            "dropped": [{"source": "ysscores", "external_id": "merge-d-1", "from": duplicate.id}],
        }
        assert audit.diff["duplicates"][0]["name"] == duplicate.name
        assert audit.diff["duplicates"][0]["competition_ids"] == sorted([shared.id, own.id])
        assert audit.diff["survivor_competition_ids"] == [shared.id]
        moved_rows = audit.diff["moved_rows"][str(duplicate.id)]
        assert moved_rows["aliases"] == [["yallakora", "al ahly merge", ""]]
        assert len(moved_rows["livesoccertv_teams"]) == 1
        assert audit.diff["aliases_added"] == [ar_normalize(duplicate.name)]

        after = await dataset_versions(session)
        assert after["teams"] == before["teams"] + 1
        assert after["matches"] == before["matches"] + 1
        assert after["channels"] == before["channels"]
        assert await _outbox_count(session) == outbox_before

    async def test_two_duplicates_both_merge_into_the_survivor(self, editor_client, session, frozen_now):
        survivor = await _team(session, "فريق موحد")
        first, second = await _team(session, "فريق موحد 1"), await _team(session, "فريق موحد 2")
        session.add_all(
            [
                TeamExternalId(source="yallakora", external_id="merge-two-1", team_id=first.id),
                TeamExternalId(source="yallakora", external_id="merge-two-2", team_id=second.id),
            ]
        )
        await session.flush()
        rival = await _team(session, "منافس موحد")
        m1 = await _match(session, first, rival, frozen_now + timedelta(days=1))
        m2 = await _match(session, rival, second, frozen_now + timedelta(days=2))
        body = _body(survivor, second, first)
        preview = await editor_client.post(PREVIEW, json=body)
        # The first duplicate by id brings its yallakora id; the second's is then the same source.
        assert preview.json()["data"]["counts"]["external_ids_moved"] == 1
        assert preview.json()["data"]["counts"]["external_ids_dropped"] == 1

        response = await editor_client.post(COMMIT, json=body, headers=if_match(preview.headers["etag"]))

        assert response.status_code == 200, response.text
        assert response.json()["data"]["merged_ids"] == sorted([first.id, second.id])
        assert (await session.get(Match, m1.id, populate_existing=True)).home_team_id == survivor.id
        assert (await session.get(Match, m2.id, populate_existing=True)).away_team_id == survivor.id
        assert len(await audit_rows(session, "teams", survivor.id)) == 1
        merged = set(await session.scalars(select(MergedEntity.old_id).where(MergedEntity.survivor_id == survivor.id)))
        assert merged == {first.id, second.id}

    async def test_an_alias_equal_to_the_survivors_name_or_already_there_is_not_added(
        self, editor_client, session, frozen_now
    ):
        survivor = await _team(session, "نادي الاسم")
        twin = await _team(session, "نادي الأسم")  # the same once normalized
        other = await _team(session, "نادي آخر للاسم")
        taken = await _team(session, "نادي محجوز")
        session.add(TeamAlias(source="manual", alias_norm=ar_normalize(taken.name), team_id=other.id))
        await session.flush()
        body = _body(survivor, twin, taken)
        preview = await editor_client.post(PREVIEW, json=body)
        assert preview.json()["data"]["counts"]["aliases_added"] == 0

        response = await editor_client.post(COMMIT, json=body, headers=if_match(preview.headers["etag"]))

        assert response.status_code == 200, response.text
        kept = await session.scalar(
            select(TeamAlias.team_id).where(
                TeamAlias.source == "manual", TeamAlias.alias_norm == ar_normalize(taken.name)
            )
        )
        assert kept == other.id

    async def test_an_admin_may_merge_too(self, admin_client, session, frozen_now):
        survivor, duplicate = await _team(session, "فريق المدير"), await _team(session, "فريق المدير نسخة")
        etag = (await admin_client.post(PREVIEW, json=_body(survivor, duplicate))).headers["etag"]

        response = await admin_client.post(COMMIT, json=_body(survivor, duplicate), headers=if_match(etag))

        assert response.status_code == 200, response.text


class TestRefusals:
    async def test_without_if_match_is_428_and_nothing_changes(self, editor_client, session, frozen_now):
        survivor, duplicate, *_ = await _pair(session, frozen_now)
        before = await dataset_versions(session)

        response = await editor_client.post(COMMIT, json=_body(survivor, duplicate))

        assert response.status_code == 428
        assert response.json()["error"]["code"] == "precondition_required"
        assert await dataset_versions(session) == before
        assert await session.get(Team, duplicate.id, populate_existing=True) is not None

    async def test_an_edit_since_the_preview_is_409_naming_the_stale_ids(self, editor_client, session, frozen_now):
        survivor, duplicate, *_ = await _pair(session, frozen_now)
        other = await _team(session, "نسخة ثالثة")
        body = _body(survivor, duplicate, other)
        etag = (await editor_client.post(PREVIEW, json=body)).headers["etag"]
        team = await editor_client.get(f"{ADMIN}/teams/{duplicate.id}")
        await editor_client.patch(
            f"{ADMIN}/teams/{duplicate.id}", json={"country": "ليبيا"}, headers=if_match(team.headers["etag"])
        )

        response = await editor_client.post(COMMIT, json=body, headers=if_match(etag))

        assert response.status_code == 409
        error = response.json()
        assert error["error"]["code"] == "edit_conflict"
        assert error["meta"]["stale_ids"] == [duplicate.id]
        assert await session.get(Team, duplicate.id, populate_existing=True) is not None

    async def test_an_etag_from_another_preview_is_stale_for_every_id(self, editor_client, session, frozen_now):
        survivor, duplicate, *_ = await _pair(session, frozen_now)
        other = await _team(session, "فريق مختلف")

        response = await editor_client.post(
            COMMIT, json=_body(survivor, duplicate), headers=if_match('"3f9a0c1d5b7e2a64c8d01f93be5a7d20"')
        )
        unrelated = await editor_client.post(PREVIEW, json=_body(survivor, other))
        mismatched = await editor_client.post(
            COMMIT, json=_body(survivor, duplicate), headers=if_match(unrelated.headers["etag"])
        )

        assert response.status_code == 409
        assert sorted(response.json()["meta"]["stale_ids"]) == sorted([survivor.id, duplicate.id])
        assert mismatched.status_code == 409
        assert duplicate.id in mismatched.json()["meta"]["stale_ids"]

    @pytest.mark.parametrize("entity_id", ["²", "¹²", "1²"], ids=["superscript-2", "superscript-12", "1-superscript-2"])
    async def test_a_merge_etag_with_a_non_ascii_digit_id_is_stale_not_500(
        self, editor_client, session, frozen_now, entity_id
    ):
        """``"²".isdigit()`` is true but ``int("²")`` raises: the id must be ASCII digits (B1-R1-14)."""
        survivor, duplicate, *_ = await _pair(session, frozen_now)
        # httpx sends a str header as ASCII; the bytes go as sent, and Starlette reads them as Latin-1.
        header = f'"m1;{entity_id}:x"'.encode("latin-1")

        response = await editor_client.post(COMMIT, json=_body(survivor, duplicate), headers={"If-Match": header})

        assert response.status_code == 409, response.text
        assert response.json()["error"]["code"] == "edit_conflict"
        assert sorted(response.json()["meta"]["stale_ids"]) == sorted([survivor.id, duplicate.id])

    async def test_a_self_match_refuses_the_commit(self, editor_client, session, frozen_now):
        survivor, duplicate, *_ = await _pair(session, frozen_now)
        derby = await _match(session, duplicate, survivor, frozen_now + timedelta(days=3))
        etag = (await editor_client.post(PREVIEW, json=_body(survivor, duplicate))).headers["etag"]

        response = await editor_client.post(COMMIT, json=_body(survivor, duplicate), headers=if_match(etag))

        assert response.status_code == 409
        assert response.json()["error"]["code"] == "merge_self_match"
        assert response.json()["meta"]["match_ids"] == [derby.id]
        assert await session.get(Team, duplicate.id, populate_existing=True) is not None

    async def test_a_missing_or_merged_id_is_404_naming_it(self, editor_client, session, frozen_now):
        survivor, duplicate, *_ = await _pair(session, frozen_now)
        gone = await _team(session, "فريق مدموج سابقاً")
        etag = (await editor_client.post(PREVIEW, json=_body(duplicate, gone))).headers["etag"]
        assert (
            await editor_client.post(COMMIT, json=_body(duplicate, gone), headers=if_match(etag))
        ).status_code == 200

        for body in (
            {"survivor_id": survivor.id, "duplicate_ids": [duplicate.id, 2**62]},
            {"survivor_id": gone.id, "duplicate_ids": [survivor.id]},
        ):
            preview = await editor_client.post(PREVIEW, json=body)
            commit = await editor_client.post(COMMIT, json=body, headers=if_match('"x"'))
            missing = [2**62] if 2**62 in body["duplicate_ids"] else [gone.id]
            for response in (preview, commit):
                assert response.status_code == 404, response.text
                assert response.json()["error"]["code"] == "merge_entity_not_found"
                assert response.json()["meta"]["ids"] == missing

    async def test_teams_of_different_sports_are_not_duplicates(self, editor_client, session):
        football = await _team(session, "فريق كرة")
        basketball = await _team(session, "فريق سلة", sport="basketball")

        response = await editor_client.post(PREVIEW, json=_body(football, basketball))
        commit = await editor_client.post(COMMIT, json=_body(football, basketball), headers=if_match('"x"'))

        for answer in (response, commit):
            assert answer.status_code == 409
            assert answer.json()["error"]["code"] == "merge_not_duplicates"

    async def test_bad_bodies_are_422(self, editor_client, session):
        survivor = await _team(session, "فريق الطلب")
        bodies = [
            {"survivor_id": survivor.id, "duplicate_ids": []},
            {"survivor_id": survivor.id, "duplicate_ids": [survivor.id]},
            {"survivor_id": survivor.id, "duplicate_ids": list(range(10_000, 10_011))},
            {"survivor_id": survivor.id, "duplicate_ids": [10_000, 10_000]},
            {"survivor_id": survivor.id},
        ]
        for body in bodies:
            for path in (PREVIEW, COMMIT):
                response = await editor_client.post(path, json=body, headers=if_match('"x"'))
                assert response.status_code == 422, (path, body, response.text)
                assert response.json()["error"]["code"] == "validation_error"

    async def test_signed_out_is_401(self, anon_admin_client):
        response = await anon_admin_client.post(PREVIEW, json={"survivor_id": 1, "duplicate_ids": [2]})
        assert response.status_code == 401


async def test_no_audit_row_is_written_by_a_refused_merge(editor_client, session, frozen_now):
    survivor, duplicate, *_ = await _pair(session, frozen_now)
    await _match(session, survivor, duplicate, frozen_now + timedelta(days=4))
    etag = (await editor_client.post(PREVIEW, json=_body(survivor, duplicate))).headers["etag"]
    await editor_client.post(COMMIT, json=_body(survivor, duplicate), headers=if_match(etag))

    count = await session.scalar(
        select(func.count()).select_from(AuditLog).where(AuditLog.action == "merge", AuditLog.entity == "teams")
    )
    assert count == 0
