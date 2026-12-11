"""Merged ids: what a merged duplicate team or channel became (FR-035, research R6).

A merge writes ``merged_entities (entity, old_id, survivor_id)``. A survivor can be merged later in
turn, so a lookup follows the chain, at most ``MAX_HOPS`` links: an id further away than that is
treated as unknown (``404``), which bounds the work a request can cause.
"""

from __future__ import annotations

from collections.abc import Iterable
from typing import Literal

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.models import MergedEntity

MergedKind = Literal["team", "channel"]
MAX_HOPS = 5


async def survivors(session: AsyncSession, entity: MergedKind, ids: Iterable[int]) -> dict[int, int]:
    """``{merged id: survivor}`` for each of ``ids`` that was merged within ``MAX_HOPS`` links.

    Ids that were never merged are absent, and so are ids whose chain is longer than ``MAX_HOPS``.
    One query per hop, whatever the number of ids.
    """
    current = {item: item for item in dict.fromkeys(ids)}  # asked id -> where its chain has got to
    resolved: dict[int, int] = {}
    for hop in range(MAX_HOPS + 1):
        if not current:
            break
        rows = await session.execute(
            select(MergedEntity.old_id, MergedEntity.survivor_id).where(
                MergedEntity.entity == entity, MergedEntity.old_id.in_(set(current.values()))
            )
        )
        step = {old: new for old, new in rows.all()}
        following: dict[int, int] = {}
        for asked, at in current.items():
            if at in step:
                following[asked] = step[at]
            elif hop > 0:
                resolved[asked] = at  # the chain ends here: this is the survivor
        current = following
    # Whatever is still moving after MAX_HOPS + 1 lookups had a chain longer than MAX_HOPS.
    return resolved


async def survivor_of(session: AsyncSession, entity: MergedKind, old_id: int) -> int | None:
    """The survivor ``old_id`` now names, or ``None`` when it was never merged (or is too far away)."""
    return (await survivors(session, entity, [old_id])).get(old_id)
