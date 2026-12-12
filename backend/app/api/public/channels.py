"""``/v1/channels/sync`` and ``/v1/channels/{id}`` routes."""

from __future__ import annotations

from datetime import datetime
from typing import Any

from fastapi import APIRouter, Depends, Query
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.deps import ETag, get_now
from app.api.envelope import Envelope, ok
from app.api.errors import EntityNotFound
from app.api.public._query import IdPath
from app.db.session import get_session
from app.schemas import public as s
from app.services import channel_sync, channels

router = APIRouter(prefix="/v1/channels", tags=["channels"])

SYNC_RESPONSES: dict[int | str, Any] = {
    400: {
        "description": "`400 sync_reset`: the cursor won't decode, is over 200 characters or is of an old "
        "format. Clear the table and sync again with no cursor",
        "content": {
            "application/json": {
                "examples": {
                    "sync_reset": {
                        "value": {
                            "success": False,
                            "data": None,
                            "error": {"code": "sync_reset", "message": "sync cursor reset"},
                            "meta": {},
                        }
                    }
                }
            }
        },
    },
    422: {"description": "`422 validation_error`"},
}


# Declared before `/{channel_id}`, which would otherwise take "sync" for an id.
@router.get(
    "/sync",
    response_model=Envelope[s.ChannelSyncPage],
    responses=SYNC_RESPONSES,
    summary="Dish carriages by delta, for the app's offline table",
    description=(
        "Without `cursor`, every live satellite carriage, over pages of at most 500. With one, the carriages "
        "changed since it (`upserts`) and those gone (`deleted_ids`: soft-deleted, a placeholder, or no longer "
        "on a satellite). `meta.more: true` means call again now with `meta.next_cursor`; `false` means up to "
        "date: store `next_cursor`. An up-to-date cursor with nothing new comes back unchanged, so the next "
        "call with it and its `ETag` can be a `304`. A row may repeat across syncs; none is skipped."
    ),
    dependencies=[Depends(ETag("channels_sync", ("channels",)))],
)
async def sync_channels(
    # No `max_length`: an over-long cursor is `400 sync_reset`, which tells the client what to do.
    cursor: str | None = Query(None, description="Opaque, from the last page's `meta.next_cursor`; ≤ 200 chars"),
    session: AsyncSession = Depends(get_session),
) -> Envelope[s.ChannelSyncPage]:
    result = await channel_sync.sync_page(session, cursor)
    meta = s.SyncMeta(next_cursor=result.next_cursor, more=result.more)
    return ok(result.page, meta.model_dump())


@router.get(
    "/{channel_id}",
    response_model=Envelope[s.ChannelDetail],
    description=(
        "A merged duplicate's id answers `200` with its survivor's body and `meta.merged_from`: the id asked "
        "for (a chain of up to 5 merges is followed). Any other missing or deleted id is `404 channel_not_found`."
    ),
    dependencies=[
        # `commentators`: its upcoming matches carry their commentator (research R10).
        Depends(
            ETag(
                "channel",
                ("channels", "satellites", "matches", "competitions", "teams", "commentators"),
                bucket_s=60,
            )
        )
    ],
)
async def get_channel(
    channel_id: IdPath,
    session: AsyncSession = Depends(get_session),
    now: datetime = Depends(get_now),
) -> Envelope[s.ChannelDetail]:
    # A merged duplicate's id answers with its survivor (FR-035): a 200, so the app's cache key keeps working.
    data, merged_from = await channels.get_channel_or_survivor(session, channel_id, now)
    if data is None:
        raise EntityNotFound("channel_not_found")
    return ok(data, s.MergedFromMeta(merged_from=merged_from).model_dump() if merged_from is not None else None)
