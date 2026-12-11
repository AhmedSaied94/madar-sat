"""``/v1/search``: one query per type over names and aliases, normalized on both sides (research R3).

Each type ranks its candidates by an exact match on ``name_norm``, then a prefix, then
``word_similarity`` at or above ``WORD_SIMILARITY_THRESHOLD`` through pg_trgm's ``<%`` operator (so the
GIN trigram indexes serve it), then id. An entity found through several of its names (its own and
its aliases) is one hit, ranked by the best of them. The user's text only ever reaches the database
as a bound parameter.
"""

from __future__ import annotations

from collections.abc import Iterable, Mapping
from typing import Any

from sqlalchemy import (
    ColumnElement,
    FromClause,
    Select,
    Text,
    and_,
    case,
    func,
    literal,
    select,
    union_all,
)
from sqlalchemy.dialects.postgresql import distinct_on
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.models import (
    Channel,
    ChannelAlias,
    Commentator,
    Competition,
    CompetitionAlias,
    MediaAsset,
    Satellite,
    Team,
    TeamAlias,
)
from app.domain.arabic import ar_normalize
from app.schemas import public as s
from app.services.common import hidden_names, media_url

# Tuned by tests/api/test_search.py (SC-002 and the typo and noise cases). One wrong, missing or extra
# letter on a 5+ letter name scores 0.55 or more («بيرميدز» → «بيراميدز» 0.55, «الزملك» → «الزمالك» 0.57,
# «اهلي» → «الاهلي» 0.6), and «ابو ظبي» → «أبوظبي» exactly 0.5. Research R3's starting 0.4 also let in
# other names sharing a word's letters («الاهلي» → «الاتحاد» 0.43, «ريال مدريد» → «ريال سوسيداد» 0.45).
WORD_SIMILARITY_THRESHOLD = 0.5
FOOTBALL = "football"
# The raw text a query may have: tashkeel and tatweel don't count toward the 64, so it may be longer,
# but not without bound (normalizing and caching a long URL is work for nothing).
RAW_Q_MAX = 256

GROUP_OF_TYPE = {
    "team": "teams",
    "competition": "competitions",
    "channel": "channels",
    "commentator": "commentators",
    "satellite": "satellites",
}


class InvalidQuery(ValueError):
    """``q`` is under 2 or over 64 characters once normalized, or over ``RAW_Q_MAX`` as typed."""


def normalize_query(q: str) -> str:
    """The normalized query, or ``InvalidQuery`` when it's outside 2–64 characters (or too long as typed)."""
    if len(q) > RAW_Q_MAX:
        raise InvalidQuery(q[:RAW_Q_MAX])
    norm = ar_normalize(q)
    if not s.SEARCH_Q_MIN <= len(norm) <= s.SEARCH_Q_MAX:
        raise InvalidQuery(q)
    return norm


def parse_types(raw: str | None) -> tuple[str, ...] | None:
    """The asked types, sorted and de-duplicated; ``None`` when ``types`` wasn't sent.

    ``ValueError`` for an empty list or an unknown type.
    """
    if raw is None:
        return None
    parts = {part.strip() for part in raw.split(",")}
    parts.discard("")
    if not parts or not parts <= set(s.SEARCH_TYPES):
        raise ValueError(raw)
    return tuple(sorted(parts))


def cache_query(params: Mapping[str, str]) -> dict[str, Any]:
    """The query the ETag and response cache key on: the normalized ``q`` and the ``types`` set.

    «الأهلي» and «الاهلي» are one entry. A value that won't parse is kept as sent, so it can't collide
    with a valid one (the handler refuses it anyway).
    """
    key: dict[str, Any] = dict(params)
    if "q" in params:
        key["q"] = ar_normalize(params["q"])
    if "types" in params:
        try:
            key["types"] = ",".join(parse_types(params["types"]) or ())
        except ValueError:
            pass
    return key


# --- Ranking -----------------------------------------------------------------------------------------


def _candidates(names: FromClause, q: str) -> Select[Any]:
    """``(eid, exact, prefix, sim, tie)`` per entity over ``names(eid, norm, tie)``, keeping those that match.

    ``tie`` is the id the order falls back to: the entity's own, or a channel name's lowest carriage.
    """
    norm = names.c.norm
    query = literal(q, Text)
    prefix = norm.startswith(q, autoescape=True)
    return (
        select(
            names.c.eid.label("eid"),
            func.bool_or(norm == query).label("exact"),
            func.bool_or(prefix).label("prefix"),
            func.max(func.word_similarity(query, norm)).label("sim"),
            func.min(names.c.tie).label("tie"),
        )
        .where((norm == query) | prefix | query.op("<%", is_comparison=True)(norm))
        .group_by(names.c.eid)
    )


def _ranked(scored: FromClause) -> list[ColumnElement[Any]]:
    return [scored.c.exact.desc(), scored.c.prefix.desc(), scored.c.sim.desc(), scored.c.tie.asc()]


async def _set_threshold(session: AsyncSession) -> None:
    # Local to this transaction, so `<%` uses the tuned threshold and every other query keeps pg_trgm's.
    await session.execute(
        select(func.set_config("pg_trgm.word_similarity_threshold", str(WORD_SIMILARITY_THRESHOLD), True))
    )


# --- One query per type ------------------------------------------------------------------------------


async def _teams(session: AsyncSession, q: str, limit: int) -> list[s.SearchHit]:
    football = Team.sport == FOOTBALL
    names = union_all(
        select(Team.id.label("eid"), Team.name_norm.label("norm"), Team.id.label("tie")).where(football),
        select(TeamAlias.team_id.label("eid"), TeamAlias.alias_norm.label("norm"), TeamAlias.team_id.label("tie"))
        .join(Team, Team.id == TeamAlias.team_id)
        .where(football),
    ).subquery("names")
    scored = _candidates(names, q).subquery("scored")
    rows = await session.execute(
        select(Team.id, Team.name, MediaAsset.path, Competition.name)
        .join(scored, scored.c.eid == Team.id)
        .outerjoin(MediaAsset, MediaAsset.id == Team.logo_asset_id)
        .outerjoin(Competition, Competition.id == Team.primary_competition_id)
        .order_by(*_ranked(scored))
        .limit(limit)
    )
    return [s.SearchHit(id=i, name=n, logo=media_url(p), subtitle=c) for i, n, p, c in rows]


async def _competitions(session: AsyncSession, q: str, limit: int) -> list[s.SearchHit]:
    football = Competition.sport == FOOTBALL
    names = union_all(
        select(Competition.id.label("eid"), Competition.name_norm.label("norm"), Competition.id.label("tie")).where(
            football
        ),
        select(
            CompetitionAlias.competition_id.label("eid"),
            CompetitionAlias.alias_norm.label("norm"),
            CompetitionAlias.competition_id.label("tie"),
        )
        .join(Competition, Competition.id == CompetitionAlias.competition_id)
        .where(football),
    ).subquery("names")
    scored = _candidates(names, q).subquery("scored")
    rows = await session.execute(
        select(Competition.id, Competition.name, MediaAsset.path)
        .join(scored, scored.c.eid == Competition.id)
        .outerjoin(MediaAsset, MediaAsset.id == Competition.logo_asset_id)
        .order_by(*_ranked(scored))
        .limit(limit)
    )
    return [s.SearchHit(id=i, name=n, logo=media_url(p)) for i, n, p in rows]


async def _commentators(session: AsyncSession, q: str, limit: int) -> list[s.SearchHit]:
    names = select(
        Commentator.id.label("eid"), Commentator.name_norm.label("norm"), Commentator.id.label("tie")
    ).subquery("names")
    scored = _candidates(names, q).subquery("scored")
    rows = await session.execute(
        select(Commentator.id, Commentator.name, MediaAsset.path)
        .join(scored, scored.c.eid == Commentator.id)
        .outerjoin(MediaAsset, MediaAsset.id == Commentator.photo_asset_id)
        .order_by(*_ranked(scored))
        .limit(limit)
    )
    return [s.SearchHit(id=i, name=n, logo=media_url(p)) for i, n, p in rows]


async def _satellites(session: AsyncSession, q: str, limit: int) -> list[s.SearchHit]:
    names = select(Satellite.id.label("eid"), Satellite.name_norm.label("norm"), Satellite.id.label("tie")).subquery(
        "names"
    )
    scored = _candidates(names, q).subquery("scored")
    rows = await session.execute(
        select(Satellite.id, Satellite.name_ar, Satellite.name_en, MediaAsset.path)
        .join(scored, scored.c.eid == Satellite.id)
        .outerjoin(MediaAsset, MediaAsset.id == Satellite.logo_asset_id)
        .order_by(*_ranked(scored))
        .limit(limit)
    )
    return [s.SearchHit(id=i, name=ar, logo=media_url(p), subtitle=en) for i, ar, en, p in rows]


def _visible_channel() -> ColumnElement[bool]:
    """A channel S14 may show: live, not a placeholder, and neither name hidden (as on match pages)."""
    hidden = hidden_names()
    return and_(
        Channel.deleted_at.is_(None),
        Channel.placeholder_source.is_(None),
        Channel.name_norm.not_in(hidden),
        func.ar_normalize(func.coalesce(Channel.display_name, "")).not_in(hidden),
    )


# Satellite carriages first, then terrestrial, then platforms (research R3's representative row).
_KIND_ORDER = case((Channel.kind == "satellite", 0), (Channel.kind == "terrestrial", 1), else_=2)


async def _channels(session: AsyncSession, q: str, limit: int) -> list[s.SearchHit]:
    """One hit per channel name: its carriages share ``name_norm``, and the hit names one of them."""
    visible = _visible_channel()
    names = union_all(
        select(Channel.name_norm.label("eid"), Channel.name_norm.label("norm"), Channel.id.label("tie")).where(visible),
        select(Channel.name_norm.label("eid"), ChannelAlias.alias_norm.label("norm"), Channel.id.label("tie"))
        .join(Channel, Channel.id == ChannelAlias.channel_id)
        .where(visible),
    ).subquery("names")
    scored = _candidates(names, q).subquery("scored")
    matched = (await session.execute(select(scored.c.eid).order_by(*_ranked(scored)).limit(limit))).scalars().all()
    if not matched:
        return []

    representatives = await session.execute(
        select(
            Channel.name_norm,
            Channel.id,
            Channel.name,
            Channel.country,
            Satellite.name_ar,
            MediaAsset.path,
        )
        .ext(distinct_on(Channel.name_norm))
        .outerjoin(Satellite, Satellite.id == Channel.satellite_id)
        .outerjoin(MediaAsset, MediaAsset.id == Channel.logo_asset_id)
        .where(visible, Channel.name_norm.in_(matched))
        .order_by(
            Channel.name_norm,
            _KIND_ORDER,
            Channel.show_in_match.desc(),
            Channel.sort_order.asc().nulls_last(),
            Channel.id,
        )
    )
    by_norm = {row[0]: row[1:] for row in representatives}
    hits: list[s.SearchHit] = []
    for norm in matched:
        channel_id, name, country, satellite_name, logo_path = by_norm[norm]
        hits.append(
            s.SearchHit(
                id=channel_id,
                # The name the query matched (``name_norm`` is computed from it), so the app can highlight it.
                name=name,
                logo=media_url(logo_path),
                subtitle=satellite_name if satellite_name is not None else country,
            )
        )
    return hits


_SEARCHES = {
    "team": _teams,
    "competition": _competitions,
    "channel": _channels,
    "commentator": _commentators,
    "satellite": _satellites,
}


async def search(
    session: AsyncSession, q: str, *, types: Iterable[str] | None = None, limit: int = s.SEARCH_LIMIT_DEFAULT
) -> s.SearchResults:
    """Every group, the asked ones filled, at most ``limit`` hits each. ``InvalidQuery`` for a bad ``q``."""
    norm = normalize_query(q)
    wanted = set(types) if types is not None else set(s.SEARCH_TYPES)
    groups: dict[str, list[s.SearchHit]] = {group: [] for group in GROUP_OF_TYPE.values()}
    await _set_threshold(session)
    for kind in s.SEARCH_TYPES:
        if kind in wanted:
            groups[GROUP_OF_TYPE[kind]] = await _SEARCHES[kind](session, norm, limit)
    return s.SearchResults(**groups)
