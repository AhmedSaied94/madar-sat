"""The bridge's shadow run: one day's diff between the bridge and the pipeline (D7 research R8).

``ops.bridge_diff`` (``tasks.py``) runs this once a day, after the bridge's evening slot, for the Cairo day
that is ending, and keeps one ``bridge_diff_reports`` row per day. Three clean days in a row are the
owner's evidence to retire the bridge (contracts/bridge-and-alerts.md).

Over that day's football matches, postponed and cancelled ones excluded:

- ``missing_matches``: matches the bridge created that no other source knows. Another source knows a
  match when it created it, or recorded an external id for it. The bridge records the old app's
  ``ysMatchId`` as an ysscores id with no URL, while ysscores' own run always stores the match page's
  URL, so a URL-less ysscores id is the bridge's and doesn't count;
- ``fewer_channels``: matches where the bridge's visible links outnumber the visible links from
  LiveSoccerTV and editors. A link keeps the importer that first brought it (``imported_by``), even after
  an editor edits it. A channel the bridge linked first stays the bridge's when LiveSoccerTV lists it
  too, so this count has false positives (``pipeline_count``): the gap list names the channels for the
  owner to judge;
- ``unresolved_teams``: team names the bridge queued (``unresolved_names``) that day.

Explained gaps are not counted, and are listed apart: a bridge link that isn't visible (hidden on the
match, a hidden name, a deleted channel), a bridge link to a placeholder, and a bridge-only match an
editor moved (``kickoff_at`` locked) or took over (a manual status). A missing match isn't counted again
for its channels.

A day is clean when the three counts are 0 **and** the bridge ran at least once that day and brought
items: with no such run there was nothing to compare, so zero gaps prove nothing. A run that found no
items keeps ``status = 'succeeded'`` but is a failure to source health (the zero-items warning), so it
doesn't count here either (B2-R1-2). ``compute`` is pure; ``load`` and ``save`` are
the two statements around it.
"""

from __future__ import annotations

from collections.abc import Sequence
from dataclasses import dataclass
from datetime import UTC, date, datetime, time, timedelta
from typing import Any

from sqlalchemy import text

from app.domain.time import CAIRO

BRIDGE = "legacy"
PIPELINE_LINK_IMPORTERS = frozenset({"livesoccertv"})  # plus an editor's own links (``imported_by`` NULL)
EXCLUDED_STATUSES = frozenset({"postponed", "cancelled"})
GAP_KINDS = ("missing_matches", "fewer_channels", "unresolved_teams")
EXPLAINED_KINDS = ("hidden_channels", "placeholders", "edited_matches")
MAX_LISTED = 200
# The beat runs at 21:30 UTC: 23:30 in Cairo in winter, 00:30 the next day in summer. Twelve hours back
# from either lands on the day that is ending.
DAY_LOOKBACK = timedelta(hours=12)

CLEAN_TEXT = "تقرير الجسر {day}: نظيف"
GAPS_TEXT = "تقرير الجسر {day}: مباريات ناقصة {missing} · قنوات أقل {fewer} · فرق غير معروفة {unresolved}"
NO_RUN_TEXT = "تقرير الجسر {day}: لم ينجح أي تشغيل للجسر، فلا مقارنة"


@dataclass(frozen=True)
class DiffMatch:
    id: int
    sport: str
    status: str
    status_source: str
    source: str
    kickoff_at: datetime | None
    competition: str
    home: str
    away: str
    locked_fields: tuple[str, ...]
    known_elsewhere: bool


@dataclass(frozen=True)
class DiffLink:
    match_id: int
    channel_id: int
    channel: str
    imported_by: str | None
    hidden_as: str | None  # None when visible; else "hidden", "deleted" or "placeholder"


@dataclass(frozen=True)
class DiffUnresolved:
    name: str
    competition: str
    state: str
    seen_count: int


@dataclass(frozen=True)
class DiffInput:
    day: date
    matches: Sequence[DiffMatch]
    links: Sequence[DiffLink]
    unresolved: Sequence[DiffUnresolved]
    bridge_runs: int


@dataclass(frozen=True)
class DiffReport:
    day: date
    clean: bool
    counts: dict[str, int]
    gaps: dict[str, list[dict[str, Any]]]
    explained: dict[str, list[dict[str, Any]]]

    def info_line(self) -> str:
        """The digest's line: «نظيف», the three counts, or that the bridge never ran that day."""
        day = self.day.isoformat()
        if self.clean:
            return CLEAN_TEXT.format(day=day)
        if not self.counts["bridge_runs"] and not any(self.counts[kind] for kind in GAP_KINDS):
            return NO_RUN_TEXT.format(day=day)
        return GAPS_TEXT.format(
            day=day,
            missing=self.counts["missing_matches"],
            fewer=self.counts["fewer_channels"],
            unresolved=self.counts["unresolved_teams"],
        )


def day_ending(now: datetime) -> date:
    """The Cairo day a run at ``now`` reports: the one ending, also when Cairo is past midnight."""
    return (now.astimezone(CAIRO) - DAY_LOOKBACK).date()


def day_bounds(day: date) -> tuple[datetime, datetime]:
    """The Cairo day as a UTC half-open range."""
    start = datetime.combine(day, time.min, tzinfo=CAIRO)
    end = datetime.combine(day + timedelta(days=1), time.min, tzinfo=CAIRO)
    return start.astimezone(UTC), end.astimezone(UTC)


# --- the rules (pure) ---------------------------------------------------------------------------


def compute(data: DiffInput) -> DiffReport:
    """Apply the rules to one day's rows."""
    found: dict[str, list[dict[str, Any]]] = {kind: [] for kind in (*GAP_KINDS, *EXPLAINED_KINDS)}
    links_of: dict[int, list[DiffLink]] = {}
    for link in data.links:
        links_of.setdefault(link.match_id, []).append(link)

    eligible = [match for match in data.matches if match.sport == "football" and match.status not in EXCLUDED_STATUSES]
    for match in sorted(eligible, key=_order):
        if match.source == BRIDGE and not match.known_elsewhere:
            why = _edited(match)
            if why is None:
                found["missing_matches"].append(_match_entry(match))
            else:
                found["edited_matches"].append({**_match_entry(match), "why": why})
            continue
        _channels(match, links_of.get(match.id, []), found)

    found["unresolved_teams"] = [
        {"name": row.name, "competition": row.competition, "state": row.state, "seen_count": row.seen_count}
        for row in data.unresolved
    ]
    counts = {kind: len(entries) for kind, entries in found.items()}
    counts["bridge_runs"] = data.bridge_runs
    clean = data.bridge_runs > 0 and not any(counts[kind] for kind in GAP_KINDS)
    return DiffReport(
        day=data.day,
        clean=clean,
        counts=counts,
        gaps={kind: found[kind][:MAX_LISTED] for kind in GAP_KINDS},
        explained={kind: found[kind][:MAX_LISTED] for kind in EXPLAINED_KINDS},
    )


def _order(match: DiffMatch) -> tuple[datetime, int]:
    return (match.kickoff_at or datetime.max.replace(tzinfo=UTC), match.id)


def _edited(match: DiffMatch) -> str | None:
    """Why an editor owns this bridge-only match now, if they do."""
    if "kickoff_at" in match.locked_fields:
        return "moved"
    if match.status_source == "manual":
        return "manual_status"
    return None


def _match_entry(match: DiffMatch) -> dict[str, Any]:
    return {
        "match_id": match.id,
        "kickoff_at": match.kickoff_at.isoformat() if match.kickoff_at is not None else None,
        "competition": match.competition,
        "home": match.home,
        "away": match.away,
    }


def _channels(match: DiffMatch, links: Sequence[DiffLink], found: dict[str, list[dict[str, Any]]]) -> None:
    """Compare one match's links, and list the bridge links that aren't visible as explained."""
    bridge = [link for link in links if link.imported_by == BRIDGE]
    if not bridge:
        return
    for link in sorted(bridge, key=lambda item: item.channel_id):
        if link.hidden_as is None:
            continue
        kind = "placeholders" if link.hidden_as == "placeholder" else "hidden_channels"
        found[kind].append(
            {"match_id": match.id, "channel_id": link.channel_id, "channel": link.channel, "why": link.hidden_as}
        )
    shown = sorted((link for link in bridge if link.hidden_as is None), key=lambda item: item.channel)
    pipeline = pipeline_count(links)
    if len(shown) > pipeline:
        found["fewer_channels"].append(
            {
                **_match_entry(match),
                "bridge": len(shown),
                "pipeline": pipeline,
                "channels": [link.channel for link in shown],
            }
        )


def pipeline_count(links: Sequence[DiffLink]) -> int:
    """One match's visible links the pipeline brought: LiveSoccerTV's and an editor's (``imported_by``).

    The contract's rule, and its known limit: LiveSoccerTV skips a channel that already has a row, so a
    channel the bridge linked first keeps ``imported_by = 'legacy'`` even when LiveSoccerTV lists it too,
    and isn't counted here. Such a match reads ``fewer_channels`` although the pipeline has the channel;
    the gap list names its channels for the owner to judge. Counting those links too needs LiveSoccerTV
    to record what it listed, and then only this function changes.
    """
    return sum(
        1
        for link in links
        if link.hidden_as is None and (link.imported_by is None or link.imported_by in PIPELINE_LINK_IMPORTERS)
    )


# --- the query and the row ----------------------------------------------------------------------

# The day's matches the bridge created or linked. ``known_elsewhere``: created by another source, or
# carrying an external id another source recorded (see the module docstring for the URL-less ysscores id).
MATCHES_SQL = """
SELECT m.id, m.sport, m.status, m.status_source, m.source, m.kickoff_at, m.competition_name,
       m.home_team_name, m.away_team_name, m.locked_fields,
       (m.source <> :bridge OR EXISTS (
            SELECT 1 FROM match_external_ids e
             WHERE e.match_id = m.id AND e.source <> :bridge
               AND NOT (e.source = 'ysscores' AND e.url IS NULL)
       )) AS known_elsewhere
  FROM matches m
 WHERE ((m.kickoff_at >= :start AND m.kickoff_at < :end) OR (m.kickoff_at IS NULL AND m.match_date = :day))
   AND (m.source = :bridge OR EXISTS (
            SELECT 1 FROM match_channels mc WHERE mc.match_id = m.id AND mc.imported_by = :bridge
       ))
"""
# Every link on those matches, with why it isn't visible: the rule of ``app.services.common.visible_link``.
LINKS_SQL = """
SELECT mc.match_id, mc.channel_id, coalesce(c.display_name, c.name) AS channel, mc.imported_by,
       CASE
         WHEN c.deleted_at IS NOT NULL THEN 'deleted'
         WHEN c.placeholder_source IS NOT NULL THEN 'placeholder'
         WHEN mc.is_hidden
           OR c.name_norm IN (SELECT name FROM hidden_channel_names)
           OR ar_normalize(coalesce(c.display_name, '')) IN (SELECT name FROM hidden_channel_names) THEN 'hidden'
       END AS hidden_as
  FROM match_channels mc
  JOIN channels c ON c.id = mc.channel_id
 WHERE mc.match_id = ANY(:ids)
"""
UNRESOLVED_SQL = """
SELECT name, competition_norm, state, seen_count
  FROM unresolved_names
 WHERE source = :bridge AND kind = 'team' AND first_seen_at >= :start AND first_seen_at < :end
 ORDER BY first_seen_at, id
"""
# The runs that brought something: health's idea of a success (a run with no items is the zero-items alarm).
BRIDGE_RUNS_SQL = """
SELECT count(*) FROM import_runs
 WHERE source = :bridge AND status IN ('succeeded', 'partial') AND items_found > 0
   AND started_at >= :start AND started_at < :end
"""


def load(session: Any, day: date) -> DiffInput:
    """Read one Cairo day's rows; nothing is written."""
    start, end = day_bounds(day)
    params = {"bridge": BRIDGE, "start": start, "end": end, "day": day}
    matches = [
        DiffMatch(
            id=int(row.id),
            sport=row.sport,
            status=row.status,
            status_source=row.status_source,
            source=row.source,
            kickoff_at=row.kickoff_at,
            competition=row.competition_name,
            home=row.home_team_name,
            away=row.away_team_name,
            locked_fields=tuple(row.locked_fields or ()),
            known_elsewhere=bool(row.known_elsewhere),
        )
        for row in session.execute(text(MATCHES_SQL), params)
    ]
    links = [
        DiffLink(
            match_id=int(row.match_id),
            channel_id=int(row.channel_id),
            channel=row.channel,
            imported_by=row.imported_by,
            hidden_as=row.hidden_as,
        )
        for row in session.execute(text(LINKS_SQL), {"ids": [match.id for match in matches]})
    ]
    unresolved = [
        DiffUnresolved(name=row.name, competition=row.competition_norm, state=row.state, seen_count=int(row.seen_count))
        for row in session.execute(text(UNRESOLVED_SQL), params)
    ]
    runs = int(session.execute(text(BRIDGE_RUNS_SQL), params).scalar_one())
    return DiffInput(day=day, matches=matches, links=links, unresolved=unresolved, bridge_runs=runs)


def save(session: Any, report: DiffReport) -> None:
    """Upsert the day's row: a re-run replaces it (the caller commits)."""
    from sqlalchemy import func
    from sqlalchemy.dialects.postgresql import insert

    from app.db.models import BridgeDiffReport

    values = {
        "day": report.day,
        "clean": report.clean,
        "counts": report.counts,
        "gaps": report.gaps,
        "explained": report.explained,
    }
    statement = insert(BridgeDiffReport).values(**values)
    session.execute(
        statement.on_conflict_do_update(
            index_elements=[BridgeDiffReport.day],
            set_={
                "clean": statement.excluded.clean,
                "counts": statement.excluded.counts,
                "gaps": statement.excluded.gaps,
                "explained": statement.excluded.explained,
                "created_at": func.now(),
            },
        )
    )
