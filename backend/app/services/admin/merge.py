"""Team and channel merges: a read-only preview, then one all-or-nothing commit (research R6, FR-033–FR-035).

A merge folds 1–10 duplicates into a survivor. The survivor keeps its id and every field; what
referenced a duplicate moves to it (data-model "Merge: what moves"); each duplicate's name becomes a
``manual`` alias of the survivor, so the importers resolve to it from now on; ``merged_entities``
records where each duplicate went, so the public API still answers its old id (FR-035).

The commit, in one transaction (R6's order):

1. lock the survivor and the duplicates ``FOR UPDATE``, in id order;
2. compare ``If-Match`` with the merge's version recomputed under the lock (``409 edit_conflict``);
3. refuse a match that would face the survivor against itself (``409 merge_self_match``);
4. move the references, add the aliases, write ``merged_entities``;
5. delete the duplicate teams, or soft-delete the duplicate channels (the sync's tombstone);
6. write one ``audit_log`` row (``action = 'merge'``), carrying enough ids to undo it by hand;
7. bump the datasets as the last statement.

It inserts no ``notification_outbox`` row: a merge is a reference fix, not news. It doesn't add the
moved matches' team fields to their ``locked_fields`` either (plan, Complexity Tracking).

The merge's version (the preview's ``ETag``) lists each entity's own version, shortened: ``"m1;<id>:<16
hex>;…"``, survivor first, then the duplicates by id. That lets a stale commit name exactly the ids
that changed; a tag that isn't for exactly these ids makes every id stale.
"""

from __future__ import annotations

from collections.abc import Sequence
from dataclasses import dataclass, field
from datetime import datetime
from typing import Any, Literal

from sqlalchemy import BigInteger, Select, delete, func, literal, or_, select, tuple_, update
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.api.errors import edit_conflict, merge_entity_not_found, merge_not_duplicates, merge_self_match
from app.auth.roles import AuthedAdmin
from app.db.models import (
    Channel,
    ChannelAlias,
    ChannelFrequencyChange,
    DeviceFollow,
    LivesoccertvTeam,
    Match,
    MatchChannel,
    MatchChannelChange,
    MergedEntity,
    NotificationOutbox,
    Team,
    TeamAlias,
    TeamCompetition,
    TeamExternalId,
    UnresolvedName,
)
from app.schemas import admin as a
from app.services.admin import versions, writer
from app.services.admin.common import asset_urls, url_of

Kind = Literal["team", "channel"]
Entity = Team | Channel

ENTITY: dict[Kind, str] = {"team": "teams", "channel": "channels"}
DATASETS: dict[Kind, tuple[str, ...]] = {"team": ("teams", "matches"), "channel": ("channels", "satellites", "matches")}
ALIAS_SOURCE = "manual"
ETAG_FORMAT = "m1"
SHORT_VERSION = 16


# --- What is being merged ---------------------------------------------------------------------------


@dataclass
class Group:
    kind: Kind
    survivor: Entity
    duplicates: list[Entity]  # by id

    @property
    def duplicate_ids(self) -> list[int]:
        return [row.id for row in self.duplicates]

    @property
    def ids(self) -> list[int]:
        return [self.survivor.id, *self.duplicate_ids]

    def all_rows(self) -> list[Entity]:
        return [self.survivor, *self.duplicates]


def _model(kind: Kind) -> type[Team] | type[Channel]:
    return Team if kind == "team" else Channel


async def load(session: AsyncSession, kind: Kind, body: a.MergeRequest, *, lock: bool) -> Group:
    """The survivor and duplicates. ``404 merge_entity_not_found`` names every missing id; then the kind rules."""
    model = _model(kind)
    wanted = [body.survivor_id, *body.duplicate_ids]
    query: Select[Any] = (
        select(model).where(model.id.in_(wanted)).order_by(model.id).execution_options(populate_existing=True)
    )
    if lock:
        query = query.with_for_update()
    rows: dict[int, Entity] = {row.id: row for row in (await session.scalars(query)).all()}
    # A merged team is deleted and a merged channel soft-deleted, so "already merged" is "missing" too.
    missing = [item for item in wanted if item not in rows or _is_deleted(rows[item])]
    if missing:
        raise merge_entity_not_found(missing)
    group = Group(kind, rows[body.survivor_id], [rows[item] for item in sorted(body.duplicate_ids)])
    _require_duplicates(group)
    return group


def _is_deleted(row: Entity) -> bool:
    return isinstance(row, Channel) and row.deleted_at is not None


def _require_duplicates(group: Group) -> None:
    """Teams of one sport; channels of one kind on one satellite (another satellite is another carriage)."""

    def key(row: Entity) -> tuple[Any, ...]:
        if isinstance(row, Team):
            return (row.sport,)
        return (row.kind, row.satellite_id)

    if any(key(row) != key(group.survivor) for row in group.duplicates):
        raise merge_not_duplicates()


# --- The merge's version --------------------------------------------------------------------------------


async def _entity_versions(session: AsyncSession, group: Group) -> dict[int, str]:
    return {row.id: (await versions.version_of(session, row)).strip('"')[:SHORT_VERSION] for row in group.all_rows()}


def merge_etag(group: Group, current: dict[int, str]) -> str:
    entries = ";".join(f"{entity_id}:{current[entity_id]}" for entity_id in group.ids)
    return f'"{ETAG_FORMAT};{entries}"'


def _parse_etag(header: str) -> dict[int, str] | None:
    """``{id: short version}`` from a merge ``ETag``; ``None`` when it isn't one."""
    parts = header.strip().strip('"').split(";")
    if parts[0] != ETAG_FORMAT:
        return None
    parsed: dict[int, str] = {}
    for part in parts[1:]:
        entity_id, _, version = part.partition(":")
        # ASCII only: ``"²".isdigit()`` is true but ``int("²")`` raises (D7 B1-R1-14).
        if not (entity_id.isascii() and entity_id.isdigit()) or not version:
            return None
        parsed[int(entity_id)] = version
    return parsed


def stale_ids(header: str, group: Group, current: dict[int, str]) -> list[int]:
    """The ids whose version moved since the preview. Every id when the tag isn't for exactly these ids."""
    sent = _parse_etag(header)
    if sent is None or set(sent) != set(group.ids):
        return sorted(group.ids)
    return sorted(entity_id for entity_id in group.ids if sent[entity_id] != current[entity_id])


async def _require_version(session: AsyncSession, group: Group, if_match: str) -> None:
    current = await _entity_versions(session, group)
    if versions.matches_etag(if_match, merge_etag(group, current)):
        return
    stale = stale_ids(if_match, group, current) or sorted(group.ids)
    changed_by, changed_at = await writer.last_change(session, ENTITY[group.kind], stale[0])
    raise edit_conflict(merge_etag(group, current), changed_by, changed_at, stale_ids=stale)


# --- What moves (read by the preview and the commit alike) ----------------------------------------------


@dataclass
class Plan:
    """What the merge would do, read before anything is written."""

    matches: list[a.MergeMatch] = field(default_factory=list)
    conflicts: list[a.MergeConflict] = field(default_factory=list)
    follows: int = 0
    aliases: list[str] = field(default_factory=list)  # the duplicates' names to add as manual aliases
    moved_external_ids: list[tuple[str, str, int]] = field(default_factory=list)  # (source, id, from team)
    dropped_external_ids: list[tuple[str, str, int]] = field(default_factory=list)
    links: int = 0
    frequency_changes: int = 0

    def counts(self) -> a.MergeCounts:
        return a.MergeCounts(
            matches=len(self.matches),
            follows=self.follows,
            aliases_added=len(self.aliases),
            external_ids_moved=len(self.moved_external_ids),
            external_ids_dropped=len(self.dropped_external_ids),
            links=self.links,
            frequency_changes=self.frequency_changes,
        )


async def _count(session: AsyncSession, query: Select[Any]) -> int:
    return int(await session.scalar(select(func.count()).select_from(query.subquery())) or 0)


async def _alias_names(session: AsyncSession, group: Group) -> list[str]:
    """The duplicates' normalized names that aren't the survivor's own and aren't a manual alias already."""
    names = [row.name_norm for row in group.duplicates if row.name_norm and row.name_norm != group.survivor.name_norm]
    names = list(dict.fromkeys(names))
    if not names:
        return []
    if group.kind == "team":
        taken_query = select(TeamAlias.alias_norm).where(
            TeamAlias.source == ALIAS_SOURCE, TeamAlias.competition_norm == "", TeamAlias.alias_norm.in_(names)
        )
    else:
        taken_query = select(ChannelAlias.alias_norm).where(
            ChannelAlias.source == ALIAS_SOURCE, ChannelAlias.alias_norm.in_(names)
        )
    taken = set((await session.scalars(taken_query)).all())
    return [name for name in names if name not in taken]


def _follow_column(kind: Kind) -> Any:
    return DeviceFollow.team_id if kind == "team" else DeviceFollow.channel_id


async def plan(session: AsyncSession, group: Group) -> Plan:
    result = Plan()
    follows = select(DeviceFollow.device_id).where(_follow_column(group.kind).in_(group.duplicate_ids))
    result.follows = await _count(session, follows)
    result.aliases = await _alias_names(session, group)
    if group.kind == "team":
        await _plan_team(session, group, result)
    else:
        await _plan_channel(session, group, result)
    return result


async def _plan_team(session: AsyncSession, group: Group, result: Plan) -> None:
    duplicates = set(group.duplicate_ids)
    everyone = set(group.ids)
    rows = await session.execute(
        select(
            Match.id,
            Match.kickoff_at,
            Match.home_team_name,
            Match.away_team_name,
            Match.home_team_id,
            Match.away_team_id,
        )
        .where(or_(Match.home_team_id.in_(duplicates), Match.away_team_id.in_(duplicates)))
        .order_by(Match.kickoff_at.asc().nulls_last(), Match.id)
    )
    for match_id, kickoff_at, home, away, home_id, away_id in rows.all():
        side: Literal["home", "away"] = "home" if home_id in duplicates else "away"
        result.matches.append(a.MergeMatch(id=match_id, kickoff_at=kickoff_at, home=home, away=away, side=side))
        if home_id in everyone and away_id in everyone:
            result.conflicts.append(a.MergeConflict(code="merge_self_match", match_id=match_id))

    external = await session.execute(
        select(TeamExternalId.source, TeamExternalId.external_id, TeamExternalId.team_id)
        .where(TeamExternalId.team_id.in_(group.ids))
        .order_by(TeamExternalId.team_id, TeamExternalId.source, TeamExternalId.external_id)
    )
    rows_by_team: dict[int, list[tuple[str, str]]] = {}
    for source, external_id, team_id in external.all():
        rows_by_team.setdefault(team_id, []).append((source, external_id))
    # One id per source on the survivor: its own first, then the duplicates' by id (data-model).
    held = {source for source, _ in rows_by_team.get(group.survivor.id, [])}
    for team_id in group.duplicate_ids:
        for source, external_id in rows_by_team.get(team_id, []):
            if source in held:
                result.dropped_external_ids.append((source, external_id, team_id))
            else:
                held.add(source)
                result.moved_external_ids.append((source, external_id, team_id))


async def _plan_channel(session: AsyncSession, group: Group, result: Plan) -> None:
    links = await session.execute(
        select(Match.id, Match.kickoff_at, Match.home_team_name, Match.away_team_name, func.count())
        .join(MatchChannel, MatchChannel.match_id == Match.id)
        .where(MatchChannel.channel_id.in_(group.duplicate_ids))
        .group_by(Match.id)
        .order_by(Match.kickoff_at.asc().nulls_last(), Match.id)
    )
    for match_id, kickoff_at, home, away, count in links.all():
        result.matches.append(a.MergeMatch(id=match_id, kickoff_at=kickoff_at, home=home, away=away, side=None))
        result.links += int(count)
    history = select(ChannelFrequencyChange.id).where(ChannelFrequencyChange.channel_id.in_(group.duplicate_ids))
    result.frequency_changes = await _count(session, history)


# --- Preview ---------------------------------------------------------------------------------------------


async def _entity_refs(session: AsyncSession, rows: Sequence[Entity]) -> list[a.MergeEntity]:
    urls = await asset_urls(session, [row.logo_asset_id for row in rows])
    return [a.MergeEntity(id=row.id, name=row.name, logo=url_of(urls, row.logo_asset_id)) for row in rows]


async def preview(session: AsyncSession, kind: Kind, body: a.MergeRequest) -> tuple[a.MergePreview, str]:
    """What the merge would move, and the version its commit must send. Locks nothing, writes nothing."""
    group = await load(session, kind, body, lock=False)
    moves = await plan(session, group)
    refs = await _entity_refs(session, group.all_rows())
    data = a.MergePreview(
        survivor=refs[0],
        duplicates=refs[1:],
        matches=moves.matches[: a.MERGE_PREVIEW_MATCHES],
        counts=moves.counts(),
        dropped_external_ids=[
            a.DroppedExternalId(source=source, external_id=external_id)
            for source, external_id, _ in moves.dropped_external_ids
        ],
        conflicts=moves.conflicts,
    )
    return data, merge_etag(group, await _entity_versions(session, group))


# --- Commit ----------------------------------------------------------------------------------------------


async def commit(
    session: AsyncSession, admin: AuthedAdmin, kind: Kind, body: a.MergeRequest, if_match: str, now: datetime
) -> a.MergeResult:
    """Steps 1–7 of the module docstring. The caller has refused a missing ``If-Match`` and commits after."""
    group = await load(session, kind, body, lock=True)
    await _require_version(session, group, if_match)
    moves = await plan(session, group)
    if moves.conflicts:
        raise merge_self_match([conflict.match_id for conflict in moves.conflicts])

    diff: dict[str, Any] = {"merged_ids": group.duplicate_ids, "counts": moves.counts().model_dump()}
    diff["duplicates"] = [await _duplicate_state(session, row) for row in group.duplicates]
    if kind == "team":
        diff.update(await _move_team_references(session, admin, group, moves))
    else:
        diff.update(await _move_channel_references(session, admin, group, moves))
    touched = await _move_common(session, group)

    session.add_all(
        MergedEntity(entity=kind, old_id=row.id, survivor_id=group.survivor.id, merged_by=admin.id)
        for row in group.duplicates
    )
    await _retire_duplicates(session, group, now)
    writer.add_audit(session, admin, ENTITY[kind], group.survivor.id, "merge", diff)
    await writer.bump_datasets(session, (*DATASETS[kind], *touched))
    return a.MergeResult(survivor_id=group.survivor.id, merged_ids=group.duplicate_ids, counts=moves.counts())


async def _duplicate_state(session: AsyncSession, row: Entity) -> dict[str, Any]:
    """The duplicate as it was: a merged team is deleted, so this is the only copy left (the runbook's undo)."""
    state = versions.row_state(row)
    if isinstance(row, Team):
        query = select(TeamCompetition.competition_id).where(TeamCompetition.team_id == row.id)
        state["competition_ids"] = sorted((await session.scalars(query)).all())
    return {"id": row.id, **state}


async def _add_aliases(session: AsyncSession, admin: AuthedAdmin, group: Group, names: list[str]) -> list[str]:
    if not names:
        return []
    survivor_id = group.survivor.id
    statement: Any
    if group.kind == "team":
        statement = (
            insert(TeamAlias)
            .values(
                [
                    {
                        "source": ALIAS_SOURCE,
                        "alias_norm": name,
                        "competition_norm": "",
                        "team_id": survivor_id,
                        "created_by": admin.id,
                    }
                    for name in names
                ]
            )
            .on_conflict_do_nothing()
            .returning(TeamAlias.alias_norm)
        )
    else:
        statement = (
            insert(ChannelAlias)
            .values(
                [
                    {"source": ALIAS_SOURCE, "alias_norm": name, "channel_id": survivor_id, "created_by": admin.id}
                    for name in names
                ]
            )
            .on_conflict_do_nothing()
            .returning(ChannelAlias.alias_norm)
        )
    return sorted((await session.scalars(statement)).all())


async def _move_team_matches(session: AsyncSession, survivor_id: int, duplicate: int) -> dict[str, list[int]]:
    home = await session.scalars(
        update(Match).where(Match.home_team_id == duplicate).values(home_team_id=survivor_id).returning(Match.id)
    )
    home_ids = sorted(home.all())
    away = await session.scalars(
        update(Match).where(Match.away_team_id == duplicate).values(away_team_id=survivor_id).returning(Match.id)
    )
    return {"home": home_ids, "away": sorted(away.all())}


async def _move_external_ids(session: AsyncSession, group: Group, moves: Plan) -> dict[str, Any]:
    """Moved to the survivor, or dropped where it already has that source. Dropped ids are kept only here."""
    if moves.dropped_external_ids:
        await session.execute(
            delete(TeamExternalId).where(
                tuple_(TeamExternalId.source, TeamExternalId.external_id).in_(
                    [(source, external_id) for source, external_id, _ in moves.dropped_external_ids]
                )
            )
        )
    await session.execute(
        update(TeamExternalId).where(TeamExternalId.team_id.in_(group.duplicate_ids)).values(team_id=group.survivor.id)
    )
    return {
        kind: [{"source": source, "external_id": external_id, "from": team_id} for source, external_id, team_id in rows]
        for kind, rows in (("moved", moves.moved_external_ids), ("dropped", moves.dropped_external_ids))
    }


async def _union_competitions(session: AsyncSession, group: Group) -> list[int]:
    """Add the duplicates' competitions to the survivor's; returns the survivor's list before."""
    survivor_id = group.survivor.id
    before = (
        await session.scalars(select(TeamCompetition.competition_id).where(TeamCompetition.team_id == survivor_id))
    ).all()
    theirs = (
        await session.scalars(
            select(TeamCompetition.competition_id).where(TeamCompetition.team_id.in_(group.duplicate_ids)).distinct()
        )
    ).all()
    if theirs:
        await session.execute(
            insert(TeamCompetition)
            .values([{"team_id": survivor_id, "competition_id": cid} for cid in sorted(theirs)])
            .on_conflict_do_nothing()
        )
    return sorted(before)


async def _move_team_rows(session: AsyncSession, survivor_id: int, duplicate: int) -> dict[str, Any]:
    """LiveSoccerTV's team rows and the aliases. Neither key includes the team, so a repoint can't collide."""
    lstv = await session.scalars(
        update(LivesoccertvTeam)
        .where(LivesoccertvTeam.team_id == duplicate)
        .values(team_id=survivor_id)
        .returning(LivesoccertvTeam.id)
    )
    aliases = await session.execute(
        update(TeamAlias)
        .where(TeamAlias.team_id == duplicate)
        .values(team_id=survivor_id)
        .returning(TeamAlias.source, TeamAlias.alias_norm, TeamAlias.competition_norm)
    )
    return {"livesoccertv_teams": sorted(lstv.all()), "aliases": sorted(list(row) for row in aliases.all())}


async def _move_team_references(session: AsyncSession, admin: AuthedAdmin, group: Group, moves: Plan) -> dict[str, Any]:
    """The team rows of data-model's table; returns what the audit diff records for an undo by hand."""
    survivor_id = group.survivor.id
    matches: dict[str, dict[str, list[int]]] = {}
    moved_rows: dict[str, dict[str, Any]] = {}
    for duplicate in group.duplicate_ids:
        matches[str(duplicate)] = await _move_team_matches(session, survivor_id, duplicate)
        moved_rows[str(duplicate)] = await _move_team_rows(session, survivor_id, duplicate)
    return {
        "matches": matches,
        "external_ids": await _move_external_ids(session, group, moves),
        "survivor_competition_ids": await _union_competitions(session, group),
        "moved_rows": moved_rows,
        "aliases_added": await _add_aliases(session, admin, group, moves.aliases),
    }


_LINK_COLUMNS = (
    MatchChannel.match_id,
    MatchChannel.is_hidden,
    MatchChannel.commentator_id,
    MatchChannel.commentator2_id,
)


def _link_state(row: Any) -> dict[str, Any]:
    return {
        "is_hidden": bool(row.is_hidden),
        "commentator_id": row.commentator_id,
        "commentator2_id": row.commentator2_id,
    }


async def _join_link(session: AsyncSession, survivor_id: int, kept: Any, link: Any) -> dict[str, Any]:
    """Both are on the match: keep the survivor's link, fill its empty commentators, hidden if either was."""
    await session.execute(
        update(MatchChannel)
        .where(MatchChannel.match_id == link.match_id, MatchChannel.channel_id == survivor_id)
        .values(
            commentator_id=kept.commentator_id if kept.commentator_id is not None else link.commentator_id,
            commentator2_id=kept.commentator2_id if kept.commentator2_id is not None else link.commentator2_id,
            is_hidden=bool(kept.is_hidden or link.is_hidden),
        )
    )
    return {"match_id": link.match_id, "survivor_before": _link_state(kept), "duplicate": _link_state(link)}


async def _move_links(session: AsyncSession, survivor_id: int, duplicate: int) -> dict[str, Any]:
    """``match_channels``: a duplicate's link moves, or joins the survivor's on the same match (data-model)."""
    theirs = (await session.execute(select(*_LINK_COLUMNS).where(MatchChannel.channel_id == duplicate))).all()
    ours_query = select(*_LINK_COLUMNS).where(
        MatchChannel.channel_id == survivor_id, MatchChannel.match_id.in_([row.match_id for row in theirs])
    )
    ours = {row.match_id: row for row in (await session.execute(ours_query)).all()}
    moved = sorted(link.match_id for link in theirs if link.match_id not in ours)
    joined = [
        await _join_link(session, survivor_id, ours[link.match_id], link) for link in theirs if link.match_id in ours
    ]
    if joined:
        await session.execute(
            delete(MatchChannel).where(
                MatchChannel.channel_id == duplicate, MatchChannel.match_id.in_([item["match_id"] for item in joined])
            )
        )
    if moved:
        await session.execute(
            update(MatchChannel)
            .where(MatchChannel.channel_id == duplicate, MatchChannel.match_id.in_(moved))
            .values(channel_id=survivor_id)
        )
    return {"moved": moved, "joined": sorted(joined, key=lambda item: item["match_id"])}


async def _move_channel_rows(session: AsyncSession, survivor_id: int, duplicate: int) -> dict[str, Any]:
    """The change log (minus rows the survivor already has), frequency history and aliases."""
    # The log of what fans were shown keeps one row per direction per match (its unique key).
    survivors_changes = select(MatchChannelChange.match_id, MatchChannelChange.action).where(
        MatchChannelChange.channel_id == survivor_id
    )
    await session.execute(
        delete(MatchChannelChange).where(
            MatchChannelChange.channel_id == duplicate,
            tuple_(MatchChannelChange.match_id, MatchChannelChange.action).in_(survivors_changes),
        )
    )
    await session.execute(
        update(MatchChannelChange).where(MatchChannelChange.channel_id == duplicate).values(channel_id=survivor_id)
    )
    history = await session.scalars(
        update(ChannelFrequencyChange)
        .where(ChannelFrequencyChange.channel_id == duplicate)
        .values(channel_id=survivor_id)
        .returning(ChannelFrequencyChange.id)
    )
    history_ids = sorted(history.all())
    aliases = await session.execute(
        update(ChannelAlias)
        .where(ChannelAlias.channel_id == duplicate)
        .values(channel_id=survivor_id)
        .returning(ChannelAlias.source, ChannelAlias.alias_norm)
    )
    return {"frequency_changes": history_ids, "aliases": sorted(list(row) for row in aliases.all())}


async def _move_channel_references(
    session: AsyncSession, admin: AuthedAdmin, group: Group, moves: Plan
) -> dict[str, Any]:
    """The channel rows of data-model's table; returns what the audit diff records for an undo by hand."""
    survivor_id = group.survivor.id
    links: dict[str, dict[str, Any]] = {}
    moved_rows: dict[str, dict[str, Any]] = {}
    for duplicate in group.duplicate_ids:
        links[str(duplicate)] = await _move_links(session, survivor_id, duplicate)
        moved_rows[str(duplicate)] = await _move_channel_rows(session, survivor_id, duplicate)
    return {
        "links": links,
        "moved_rows": moved_rows,
        "aliases_added": await _add_aliases(session, admin, group, moves.aliases),
    }


async def _move_common(session: AsyncSession, group: Group) -> list[str]:
    """Follows, the unresolved-names queue and pending pushes; the extra datasets those changes touch."""
    survivor_id, duplicates = group.survivor.id, group.duplicate_ids
    column = _follow_column(group.kind)
    # A device that follows both keeps one row (the unique key, ON CONFLICT DO NOTHING).
    await session.execute(
        insert(DeviceFollow)
        .from_select(
            ["device_id", column.key],
            select(DeviceFollow.device_id, literal(survivor_id, BigInteger)).where(column.in_(duplicates)).distinct(),
        )
        .on_conflict_do_nothing()
    )
    await session.execute(delete(DeviceFollow).where(column.in_(duplicates)))

    touched: list[str] = []
    unresolved = await session.execute(
        update(UnresolvedName)
        .where(UnresolvedName.kind == group.kind, UnresolvedName.target_id.in_(duplicates))
        .values(target_id=survivor_id)
    )
    if getattr(unresolved, "rowcount", 0):
        touched.append("unresolved_names")

    key = f"{group.kind}_id"
    pending = await session.scalars(
        select(NotificationOutbox).where(
            NotificationOutbox.status == "pending",
            NotificationOutbox.audience["kind"].astext == group.kind,
            NotificationOutbox.audience[key].astext.in_([str(item) for item in duplicates]),
        )
    )
    rewritten = False
    for row in pending.all():
        row.audience = {**row.audience, key: survivor_id}
        rewritten = True
    if rewritten:
        touched.append("outbox")
    return touched


async def _retire_duplicates(session: AsyncSession, group: Group, now: datetime) -> None:
    """Teams are deleted (nothing references them any more); channels soft-deleted, the sync's tombstone."""
    for row in group.duplicates:
        if isinstance(row, Team):
            await session.delete(row)
        else:
            row.deleted_at = now
            row.updated_at = now
    await writer.flush(session)
