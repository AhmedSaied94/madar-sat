"""A11: broadcaster presets are created, renamed and deleted through the writer (T013, research R7).

Hidden channel names keep their own tests in ``test_lists.py``.
"""

from __future__ import annotations

from tests.admin.helpers import ADMIN, audit_rows, changed_datasets, create, dataset_versions, if_match, make_asset

PRESETS = f"{ADMIN}/broadcast-presets"
ENTITY = "broadcast_presets"
BUMPED = {"broadcast_presets", "matches"}


async def _listed(client, preset_id: int) -> dict | None:
    response = await client.get(PRESETS)
    assert response.status_code == 200, response.text
    return next((item for item in response.json()["data"] if item["id"] == preset_id), None)


class TestCreate:
    async def test_create_answers_201_with_the_item_and_its_version(self, editor_client, session):
        before = await dataset_versions(session)

        preset = await create(editor_client, PRESETS, {"name": "  قناة أون سبورت  "})

        assert preset["name"] == "قناة أون سبورت"
        assert (preset["logo_asset_id"], preset["logo"]) == (None, None)
        assert preset["version"] == preset["_etag"]
        assert await changed_datasets(session, before) == BUMPED
        [audit] = await audit_rows(session, ENTITY, preset["id"])
        assert audit.action == "create"
        assert audit.admin_user_id == editor_client.admin.id
        assert audit.diff["name"] == [None, "قناة أون سبورت"]

    async def test_the_list_carries_the_same_version(self, editor_client):
        preset = await create(editor_client, PRESETS, {"name": "قناة النسخة"})

        listed = await _listed(editor_client, preset["id"])

        assert listed is not None
        assert listed["version"] == preset["_etag"]

    async def test_create_with_a_logo_serves_its_url(self, editor_client, session):
        asset_id = await make_asset(session, "preset-new-logo")

        preset = await create(editor_client, PRESETS, {"name": "قناة بشعار", "logo_asset_id": asset_id})

        assert preset["logo_asset_id"] == asset_id
        assert preset["logo"]

    async def test_a_missing_logo_asset_is_a_validation_error(self, editor_client, session):
        before = await dataset_versions(session)

        response = await editor_client.post(PRESETS, json={"name": "قناة بلا شعار", "logo_asset_id": 2**62})

        assert response.status_code == 422, response.text
        assert {"loc": ["body", "logo_asset_id"], "type": "not_found"} in response.json()["meta"]["errors"]
        assert await changed_datasets(session, before) == set()

    async def test_a_used_name_is_already_exists(self, editor_client, session):
        await create(editor_client, PRESETS, {"name": "قناة مكررة"})
        before = await dataset_versions(session)

        response = await editor_client.post(PRESETS, json={"name": "قناة مكررة"})

        assert response.status_code == 409, response.text
        assert response.json()["error"]["code"] == "already_exists"
        assert response.json()["meta"] == {"field": "name"}
        assert await changed_datasets(session, before) == set()

    async def test_a_card_sharing_label_is_refused(self, editor_client):
        response = await editor_client.post(PRESETS, json={"name": "beIN VIP"})

        assert response.status_code == 422, response.text
        assert {"loc": ["body", "name"], "type": "card_sharing_label"} in response.json()["meta"]["errors"]

    async def test_unknown_fields_are_refused(self, editor_client):
        response = await editor_client.post(PRESETS, json={"name": "قناة", "sort_order": 1})

        assert response.status_code == 422, response.text

    async def test_the_list_etag_follows_a_create(self, editor_client):
        before = (await editor_client.get(PRESETS)).headers["etag"]

        await create(editor_client, PRESETS, {"name": "قناة إي تاج للقائمة"})

        assert (await editor_client.get(PRESETS)).headers["etag"] != before


class TestRename:
    async def test_a_rename_needs_if_match(self, editor_client):
        preset = await create(editor_client, PRESETS, {"name": "قناة أ"})

        response = await editor_client.patch(f"{PRESETS}/{preset['id']}", json={"name": "قناة ب"})

        assert response.status_code == 428, response.text
        assert response.json()["error"]["code"] == "precondition_required"

    async def test_a_stale_version_is_an_edit_conflict(self, editor_client):
        preset = await create(editor_client, PRESETS, {"name": "قناة أ"})
        first = await editor_client.patch(
            f"{PRESETS}/{preset['id']}", json={"name": "قناة ب"}, headers=if_match(preset["_etag"])
        )
        assert first.status_code == 200, first.text

        stale = await editor_client.patch(
            f"{PRESETS}/{preset['id']}", json={"name": "قناة ج"}, headers=if_match(preset["_etag"])
        )

        assert stale.status_code == 409, stale.text
        body = stale.json()
        assert body["error"]["code"] == "edit_conflict"
        assert body["meta"]["current_etag"] == first.headers["etag"]
        assert body["meta"]["changed_by"] == {"kind": "admin", "name": editor_client.admin.name}

    async def test_a_rename_audits_bumps_and_returns_the_new_version(self, editor_client, session):
        preset = await create(editor_client, PRESETS, {"name": "قناة قديمة"})
        before = await dataset_versions(session)

        response = await editor_client.patch(
            f"{PRESETS}/{preset['id']}", json={"name": "قناة جديدة"}, headers=if_match(preset["_etag"])
        )

        assert response.status_code == 200, response.text
        data = response.json()["data"]
        assert data["name"] == "قناة جديدة"
        assert data["version"] == response.headers["etag"] != preset["_etag"]
        assert await changed_datasets(session, before) == BUMPED
        update = [row for row in await audit_rows(session, ENTITY, preset["id"]) if row.action == "update"]
        assert [row.diff for row in update] == [{"name": ["قناة قديمة", "قناة جديدة"]}]
        assert (await _listed(editor_client, preset["id"]))["version"] == response.headers["etag"]

    async def test_a_logo_is_set_then_cleared_with_null(self, editor_client, session):
        asset_id = await make_asset(session, "preset-rename-logo")
        preset = await create(editor_client, PRESETS, {"name": "قناة الشعار"})

        with_logo = await editor_client.patch(
            f"{PRESETS}/{preset['id']}", json={"logo_asset_id": asset_id}, headers=if_match(preset["_etag"])
        )
        assert with_logo.status_code == 200, with_logo.text
        assert with_logo.json()["data"]["logo_asset_id"] == asset_id
        assert with_logo.json()["data"]["name"] == "قناة الشعار"

        cleared = await editor_client.patch(
            f"{PRESETS}/{preset['id']}", json={"logo_asset_id": None}, headers=if_match(with_logo.headers["etag"])
        )
        assert cleared.status_code == 200, cleared.text
        assert (cleared.json()["data"]["logo_asset_id"], cleared.json()["data"]["logo"]) == (None, None)

    async def test_a_null_name_is_refused(self, editor_client):
        preset = await create(editor_client, PRESETS, {"name": "قناة الاسم"})

        response = await editor_client.patch(
            f"{PRESETS}/{preset['id']}", json={"name": None}, headers=if_match(preset["_etag"])
        )

        assert response.status_code == 422, response.text
        assert {"loc": ["body", "name"], "type": "null_not_allowed"} in response.json()["meta"]["errors"]

    async def test_renaming_to_another_presets_name_is_already_exists(self, editor_client):
        await create(editor_client, PRESETS, {"name": "قناة موجودة"})
        preset = await create(editor_client, PRESETS, {"name": "قناة أخرى"})

        response = await editor_client.patch(
            f"{PRESETS}/{preset['id']}", json={"name": "قناة موجودة"}, headers=if_match(preset["_etag"])
        )

        assert response.status_code == 409, response.text
        assert response.json()["error"]["code"] == "already_exists"
        assert response.json()["meta"] == {"field": "name"}

    async def test_a_rename_to_the_same_name_writes_nothing(self, editor_client, session):
        preset = await create(editor_client, PRESETS, {"name": "قناة ثابتة"})
        before = await dataset_versions(session)

        response = await editor_client.patch(
            f"{PRESETS}/{preset['id']}", json={"name": "قناة ثابتة"}, headers=if_match(preset["_etag"])
        )

        assert response.status_code == 200, response.text
        assert response.headers["etag"] == preset["_etag"]
        assert await changed_datasets(session, before) == set()
        assert [row.action for row in await audit_rows(session, ENTITY, preset["id"])] == ["create"]

    async def test_an_unknown_preset_is_404(self, editor_client):
        response = await editor_client.patch(f"{PRESETS}/{2**62}", json={"name": "قناة"}, headers=if_match('"x"'))

        assert response.status_code == 404, response.text
        assert response.json()["error"]["code"] == "broadcast_preset_not_found"


class TestDelete:
    async def test_a_delete_needs_if_match(self, editor_client):
        preset = await create(editor_client, PRESETS, {"name": "قناة للحذف"})

        response = await editor_client.delete(f"{PRESETS}/{preset['id']}")

        assert response.status_code == 428, response.text
        assert await _listed(editor_client, preset["id"]) is not None

    async def test_a_stale_delete_is_an_edit_conflict(self, editor_client):
        preset = await create(editor_client, PRESETS, {"name": "قناة للحذف"})
        renamed = await editor_client.patch(
            f"{PRESETS}/{preset['id']}", json={"name": "قناة للحذف 2"}, headers=if_match(preset["_etag"])
        )
        assert renamed.status_code == 200, renamed.text

        response = await editor_client.delete(f"{PRESETS}/{preset['id']}", headers=if_match(preset["_etag"]))

        assert response.status_code == 409, response.text
        assert response.json()["error"]["code"] == "edit_conflict"
        assert await _listed(editor_client, preset["id"]) is not None

    async def test_a_delete_removes_audits_and_bumps(self, editor_client, session):
        preset = await create(editor_client, PRESETS, {"name": "قناة تحذف"})
        before = await dataset_versions(session)

        response = await editor_client.delete(f"{PRESETS}/{preset['id']}", headers=if_match(preset["_etag"]))

        assert response.status_code == 200, response.text
        assert response.json()["success"] is True and response.json()["data"] is None
        assert await _listed(editor_client, preset["id"]) is None
        assert await changed_datasets(session, before) == BUMPED
        delete = [row for row in await audit_rows(session, ENTITY, preset["id"]) if row.action == "delete"]
        assert [row.diff["name"] for row in delete] == [["قناة تحذف", None]]

    async def test_an_unknown_preset_is_404(self, editor_client):
        response = await editor_client.delete(f"{PRESETS}/{2**62}", headers=if_match('"x"'))

        assert response.status_code == 404, response.text
        assert response.json()["error"]["code"] == "broadcast_preset_not_found"


async def test_an_admin_may_write_presets_too(admin_client):
    preset = await create(admin_client, PRESETS, {"name": "قناة المدير"})

    response = await admin_client.delete(f"{PRESETS}/{preset['id']}", headers=if_match(preset["_etag"]))

    assert response.status_code == 200, response.text


async def test_anonymous_writes_are_refused(anon_admin_client):
    response = await anon_admin_client.post(PRESETS, json={"name": "قناة"})

    assert response.status_code == 401, response.text
