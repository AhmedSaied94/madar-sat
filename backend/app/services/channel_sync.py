"""``/v1/channels/sync``: dish carriages by delta, keyed on ``channels.sync_xid`` (research R1, R2).

``sync_xid`` is the id of the transaction that last changed a served column (trigger
``channels_set_sync_xid``, revision 0010). A page reads rows with ``sync_xid >= floor`` in
``(sync_xid, id)`` order, after the cursor's position, at most ``PAGE_SIZE`` of them.

**The floor.** Every transaction with an id below a snapshot's ``xmin`` had finished when the
snapshot was taken, and every change a page couldn't see belongs to a transaction at or above the
``xmin`` read before it. A pass (the pages from one up-to-date cursor to the next) therefore hands out,
as the next floor, the ``xmin`` read **before its first page**, carried in the continuation cursor.
The last page's ``xmin`` would be wrong: a transaction open during the first page whose rows sort
behind the pass's position, committed before the last page, would sit below it and never be sent.
A row may be sent twice; none is skipped. Upserts are idempotent.

**What a row is.** A row with a satellite (``satellite`` and ``terrestrial`` carriages, which S5.2
lists online too), not soft-deleted and not an importer's placeholder, is an upsert. Any other row the
scan sees (soft-deleted, a placeholder, now a platform) is a deleted id. The first pass (no cursor)
sends only live rows and no deleted ids. Hidden channel names aren't applied, as on
``/v1/satellites/{id}/channels``.

**The cursor** is opaque URL-safe base64 of compact JSON ``{v, f, n, a, full}``: the format version, the
floor, the pass's start ``xmin``, the position ``[sync_xid, id]`` (null for an up-to-date cursor) and
whether this is the first pass. ``v`` hashes the media host and the contract version, so a change of
either sends every client ``sync_reset``. A cursor has no expiry: soft-deleted rows are the tombstones
and are kept.
"""

from __future__ import annotations

import base64
import binascii
import hashlib
import json
from dataclasses import dataclass
from typing import Any

from sqlalchemy import BigInteger, ColumnElement, Text, and_, cast, func, literal, select, tuple_
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.types import UserDefinedType

from app.api.errors import sync_reset
from app.db.models import Channel, MediaAsset
from app.schemas import public as s
from app.services.common import media_url
from app.settings import get_settings

# Read at call time, so a test can shrink it.
PAGE_SIZE = s.SYNC_PAGE_SIZE
# Bumped when a synced row's shape or meaning changes.
CURSOR_FORMAT = "sync-1"
_KEYS = frozenset({"v", "f", "n", "a", "full"})


class _Xid8(UserDefinedType[int]):
    """The SQL name ``xid8``, for casting a bound integer: PostgreSQL has no ``bigint`` → ``xid8`` cast."""

    cache_ok = True

    def get_col_spec(self, **kw: Any) -> str:
        return "xid8"


def _xid(value: int) -> ColumnElement[Any]:
    return cast(cast(literal(value, BigInteger), Text), _Xid8())


@dataclass(frozen=True)
class Cursor:
    """``floor``: lowest ``sync_xid`` read; ``start``: the pass's first ``xmin``; ``after``: the position."""

    floor: int
    start: int
    after: tuple[int, int] | None
    full: bool


@dataclass(frozen=True)
class SyncResult:
    page: s.ChannelSyncPage
    next_cursor: str
    more: bool


def cursor_version() -> str:
    settings = get_settings()
    raw = f"{CURSOR_FORMAT}|{settings.media_base_url}|{settings.contract_version}"
    return hashlib.sha256(raw.encode("utf-8")).hexdigest()[:8]


def encode_cursor(cursor: Cursor) -> str:
    payload = {
        "v": cursor_version(),
        "f": cursor.floor,
        "n": cursor.start,
        "a": list(cursor.after) if cursor.after is not None else None,
        "full": cursor.full,
    }
    raw = json.dumps(payload, separators=(",", ":")).encode("utf-8")
    return base64.urlsafe_b64encode(raw).decode("ascii").rstrip("=")


# ``sync_xid`` (an ``xid8``) is bound through ``bigint`` and ``channels.id`` is a ``bigint``: a forged value
# past it can't be bound, so it is a reset, not a 500 (D7 B1-R1-7).
_COUNT_MAX = 2**63 - 1


def _count(value: Any) -> int:
    """A ``bigint`` from JSON, from 0; ``bool`` is an ``int`` in Python and is refused."""
    if isinstance(value, bool) or not isinstance(value, int) or not 0 <= value <= _COUNT_MAX:
        raise ValueError("not a count")
    return value


def decode_cursor(value: str) -> Cursor:
    """The cursor, or ``400 sync_reset`` when it won't decode, is too long or is of another version."""
    if not value or len(value) > s.SYNC_CURSOR_MAX:
        raise sync_reset()
    try:
        raw = base64.urlsafe_b64decode(value + "=" * (-len(value) % 4))
        payload = json.loads(raw)
        if not isinstance(payload, dict) or set(payload) != _KEYS or payload["v"] != cursor_version():
            raise ValueError("not a cursor")
        after_raw = payload["a"]
        after: tuple[int, int] | None = None
        if after_raw is not None:
            if not isinstance(after_raw, list) or len(after_raw) != 2:
                raise ValueError("not a position")
            after = (_count(after_raw[0]), _count(after_raw[1]))
        if not isinstance(payload["full"], bool):
            raise ValueError("not a flag")
        return Cursor(floor=_count(payload["f"]), start=_count(payload["n"]), after=after, full=payload["full"])
    except (ValueError, TypeError, binascii.Error, UnicodeDecodeError):
        raise sync_reset() from None


def _is_live() -> ColumnElement[bool]:
    return and_(Channel.satellite_id.is_not(None), Channel.deleted_at.is_(None), Channel.placeholder_source.is_(None))


def _carriage(channel: Channel, logo_path: str | None) -> s.SyncCarriage:
    frequency = None
    if channel.frequency_mhz is not None:
        frequency = s.Frequency(mhz=channel.frequency_mhz, pol=channel.polarization, sr=channel.symbol_rate)
    assert channel.satellite_id is not None  # only live rows become upserts
    return s.SyncCarriage(
        id=channel.id,
        name=channel.name,
        display_name=channel.display_name,
        logo=media_url(logo_path),
        category=channel.category,
        satellite_id=channel.satellite_id,
        frequency=frequency,
        frequency_note=channel.frequency_note,
        access=channel.access,
        provider=channel.provider,
        package=channel.package,
        beam=channel.beam,
        country=channel.country,
        frequency_changed_at=channel.frequency_changed_at,
    )


async def _snapshot_xmin(session: AsyncSession) -> int:
    xmin = cast(cast(func.pg_snapshot_xmin(func.pg_current_snapshot()), Text), BigInteger)
    return int((await session.execute(select(xmin))).scalar_one())


async def sync_page(session: AsyncSession, cursor: str | None) -> SyncResult:
    """One page from ``cursor`` (``None``: the first sync). Raises ``sync_reset`` for a bad cursor."""
    state = decode_cursor(cursor) if cursor is not None else None
    # Before the page's query, so it can only be lower than the query's own snapshot's: safe.
    xmin = await _snapshot_xmin(session)
    if state is None:
        state = Cursor(floor=0, start=xmin, after=None, full=True)
    elif state.after is None:
        state = Cursor(floor=state.floor, start=xmin, after=None, full=state.full)

    conditions: list[ColumnElement[bool]] = [Channel.sync_xid >= _xid(state.floor)]
    if state.after is not None:
        conditions.append(
            tuple_(Channel.sync_xid, Channel.id) > tuple_(_xid(state.after[0]), literal(state.after[1], BigInteger))
        )
    if state.full:
        conditions.append(_is_live())

    size = PAGE_SIZE
    rows = (
        await session.execute(
            select(Channel, MediaAsset.path)
            .outerjoin(MediaAsset, MediaAsset.id == Channel.logo_asset_id)
            .where(*conditions)
            .order_by(Channel.sync_xid, Channel.id)
            .limit(size + 1)
        )
    ).all()
    more = len(rows) > size
    rows = rows[:size]

    upserts: list[s.SyncCarriage] = []
    deleted: list[int] = []
    for channel, logo_path in rows:
        live = channel.satellite_id is not None and channel.deleted_at is None and channel.placeholder_source is None
        if live:
            upserts.append(_carriage(channel, logo_path))
        else:
            deleted.append(channel.id)
    page = s.ChannelSyncPage(upserts=upserts, deleted_ids=deleted)

    if more:
        last = rows[-1][0]
        following = Cursor(floor=state.floor, start=state.start, after=(last.sync_xid, last.id), full=state.full)
        return SyncResult(page=page, next_cursor=encode_cursor(following), more=True)
    if cursor is not None and not rows and decode_cursor(cursor).after is None:
        # Up to date and nothing new: the same cursor, so its ETag repeats and the client gets a 304.
        return SyncResult(page=page, next_cursor=cursor, more=False)
    done = Cursor(floor=state.start, start=state.start, after=None, full=False)
    return SyncResult(page=page, next_cursor=encode_cursor(done), more=False)
