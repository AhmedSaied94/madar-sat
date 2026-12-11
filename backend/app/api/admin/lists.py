"""Small lists for A3, A4 and A11: broadcast presets, always-hidden channel names (contracts/admin-api.md).

D7 makes the presets writable from A11 (research R7): create, rename and delete, each through the writer
with ``If-Match`` on rename and delete. Hidden names keep their D2 routes, idempotent and without ``If-Match``.
"""

from __future__ import annotations

from typing import Annotated

from fastapi import APIRouter, Depends, Path, Response

from app.api.admin import _docs
from app.api.admin._common import ETAG_HEADER, Db, Editor, IdPath, IfMatch, Now, set_etag
from app.api.deps import ETag
from app.api.envelope import Envelope, ok
from app.auth.roles import require_editor
from app.schemas import NO_NUL_PATTERN
from app.schemas import admin as a
from app.schemas import admin_examples as ex
from app.services.admin import lists as service

router = APIRouter(prefix="/admin/api", tags=["lists"], dependencies=[Depends(require_editor)])

_HIDDEN_NOT_FOUND = _docs.not_found("hidden_name_not_found")
_PRESET_NOT_FOUND = _docs.not_found("broadcast_preset_not_found")
_PRESET_EXISTS = _docs.error_response(
    "Another preset has this name", already_exists=_docs.error_value("already_exists", {"field": "name"})
)
_PRESET_CONFLICT_OR_EXISTS = _docs.merged(
    "`If-Match` is stale, or another preset has this name", _docs.EDIT_CONFLICT, _PRESET_EXISTS
)
_PRESET_VALIDATION = _docs.error_response(
    "Validation error",
    validation_error=_docs.error_value(
        "validation_error", {"errors": [{"loc": ["body", "name"], "type": "card_sharing_label"}]}
    ),
    logo_not_found=_docs.error_value(
        "validation_error", {"errors": [{"loc": ["body", "logo_asset_id"], "type": "not_found"}]}
    ),
)


@router.get(
    "/broadcast-presets",
    response_model=Envelope[list[a.BroadcastPreset]],
    responses={
        200: {
            "description": "Presets, with the list's `ETag`",
            **ETAG_HEADER,
            **_docs.ok_example("presets_ok", [ex.BROADCAST_PRESET], _docs.LIST_META),
        },
        **_docs.AUTHED,
        304: _docs.NOT_MODIFIED,
    },
    summary="Broadcaster presets for A4's slots and A11; each item's `version` is its `If-Match`",
    dependencies=[Depends(ETag("admin_broadcast_presets", ("broadcast_presets",)))],
)
async def list_broadcast_presets(session: Db) -> Envelope[list[a.BroadcastPreset]]:
    return ok(await service.broadcast_presets(session))


@router.post(
    "/broadcast-presets",
    status_code=201,
    response_model=Envelope[a.BroadcastPreset],
    responses={
        201: {
            "description": "Created, with its `ETag` (the same value as `version`)",
            **ETAG_HEADER,
            **_docs.ok_example("preset_ok", ex.BROADCAST_PRESET),
        },
        **_docs.AUTHED,
        409: _PRESET_EXISTS,
        422: _PRESET_VALIDATION,
    },
    summary="A11: add a broadcaster preset (takes no `If-Match`; bumps `broadcast_presets`, `matches`)",
)
async def create_broadcast_preset(
    body: a.BroadcastPresetCreate, response: Response, session: Db, admin: Editor
) -> Envelope[a.BroadcastPreset]:
    preset = await service.create_preset(session, admin, body)
    await session.commit()
    item = await service.preset_view(session, preset)
    set_etag(response, item.version)
    return ok(item)


@router.patch(
    "/broadcast-presets/{preset_id}",
    response_model=Envelope[a.BroadcastPreset],
    responses={
        200: {
            "description": "The saved preset, with its new `ETag`",
            **ETAG_HEADER,
            **_docs.ok_example("preset_ok", ex.BROADCAST_PRESET),
        },
        **_docs.AUTHED,
        404: _PRESET_NOT_FOUND,
        409: _PRESET_CONFLICT_OR_EXISTS,
        422: _PRESET_VALIDATION,
        428: _docs.PRECONDITION_REQUIRED,
    },
    summary="A11: rename a preset or change its logo (`null` clears the logo)",
)
async def patch_broadcast_preset(
    preset_id: IdPath,
    body: a.BroadcastPresetPatch,
    response: Response,
    session: Db,
    admin: Editor,
    now: Now,
    if_match: IfMatch = None,
) -> Envelope[a.BroadcastPreset]:
    preset = await service.update_preset(session, admin, preset_id, body, if_match, now)
    await session.commit()
    item = await service.preset_view(session, preset)
    set_etag(response, item.version)
    return ok(item)


@router.delete(
    "/broadcast-presets/{preset_id}",
    response_model=Envelope[None],
    responses={
        200: {"description": "Deleted", **_docs.ok_example("preset_deleted", None)},
        **_docs.AUTHED,
        404: _PRESET_NOT_FOUND,
        409: _docs.EDIT_CONFLICT,
        428: _docs.PRECONDITION_REQUIRED,
    },
    summary="A11: delete a preset (matches keep the label they copied)",
)
async def delete_broadcast_preset(
    preset_id: IdPath, session: Db, admin: Editor, now: Now, if_match: IfMatch = None
) -> Envelope[None]:
    await service.remove_preset(session, admin, preset_id, if_match, now)
    await session.commit()
    return ok(None)


@router.get(
    "/hidden-channel-names",
    response_model=Envelope[list[a.HiddenChannelName]],
    responses={
        200: {
            "description": "Hidden names, with the list's `ETag`",
            **ETAG_HEADER,
            **_docs.ok_example("hidden_names_ok", [ex.HIDDEN_CHANNEL_NAME], _docs.LIST_META),
        },
        **_docs.AUTHED,
        304: _docs.NOT_MODIFIED,
    },
    summary="Channel names hidden from every match page («مخفية دائماً»)",
    dependencies=[Depends(ETag("admin_hidden_channel_names", ("matches", "channels")))],
)
async def list_hidden_channel_names(session: Db) -> Envelope[list[a.HiddenChannelName]]:
    return ok(await service.hidden_names(session))


@router.post(
    "/hidden-channel-names",
    status_code=201,
    response_model=Envelope[a.HiddenChannelName],
    responses={
        201: {"description": "Added; `name` is the normalized form"},
        200: {"model": Envelope[a.HiddenChannelName], "description": "Already hidden"},
        **_docs.AUTHED,
        422: _docs.VALIDATION,
    },
    summary="Hide a channel name everywhere (idempotent; takes no `If-Match`)",
)
async def add_hidden_channel_name(
    body: a.HiddenChannelNameCreate, response: Response, session: Db, admin: Editor
) -> Envelope[a.HiddenChannelName]:
    name, created = await service.add_hidden_name(session, admin, body.name)
    await session.commit()
    response.status_code = 201 if created else 200
    return ok(a.HiddenChannelName(name=name))


@router.delete(
    "/hidden-channel-names/{name}",
    response_model=Envelope[None],
    responses={**_docs.AUTHED, 404: _HIDDEN_NOT_FOUND},
    summary="Show a channel name again (the name is URL-encoded)",
)
async def remove_hidden_channel_name(
    name: Annotated[str, Path(min_length=1, max_length=120, pattern=NO_NUL_PATTERN)], session: Db, admin: Editor
) -> Envelope[None]:
    await service.remove_hidden_name(session, admin, name)
    await session.commit()
    return ok(None)
