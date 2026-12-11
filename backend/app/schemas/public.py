"""Pydantic response models for the public API — these *are* the contract.

Shapes match ``specs/001-d01-foundation/contracts/public-api-v1.md`` exactly. Optional
fields are present and ``null``, never omitted.
"""

from __future__ import annotations

from datetime import date, datetime
from enum import StrEnum
from typing import Annotated, Any, Literal
from uuid import UUID
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError

from pydantic import BaseModel, ConfigDict, Field, StringConstraints, field_validator


class Status(StrEnum):
    scheduled = "scheduled"
    live = "live"
    halftime = "halftime"
    extra_time = "extra_time"
    penalties = "penalties"
    finished = "finished"
    postponed = "postponed"
    cancelled = "cancelled"
    abandoned = "abandoned"


class Period(StrEnum):
    first_half = "1H"
    second_half = "2H"
    extra_first = "ET1"
    extra_second = "ET2"


class Polarization(StrEnum):
    h = "H"
    v = "V"
    l = "L"  # noqa: E741
    r = "R"


class Access(StrEnum):
    free = "free"
    encrypted = "encrypted"


class Beam(StrEnum):
    wide = "wide"
    narrow = "narrow"


class Category(StrEnum):
    sports = "sports"
    entertainment = "entertainment"


class Sport(StrEnum):
    football = "football"
    basketball = "basketball"
    handball = "handball"
    volleyball = "volleyball"
    tennis = "tennis"


class Kind(StrEnum):
    satellite = "satellite"
    terrestrial = "terrestrial"
    platform = "platform"


# --- Shared shapes ------------------------------------------------------------


class Frequency(BaseModel):
    mhz: int
    pol: Polarization
    sr: int


class SatelliteRef(BaseModel):
    id: int
    slug: str
    name_ar: str
    name_en: str
    orbital_position: float | None


class TeamRef(BaseModel):
    id: int | None
    name: str
    logo: str | None


class CompetitionRef(BaseModel):
    id: int | None
    name: str
    logo: str | None
    stage: str | None
    priority: int | None


class Score(BaseModel):
    home: int
    away: int
    home_pen: int | None
    away_pen: int | None


class CommentatorRef(BaseModel):
    id: int
    name: str
    image: str | None
    audio: str | None


class NamedRef(BaseModel):
    """A minimal named entity reference: ``{id, name, logo}``."""

    id: int
    name: str
    logo: str | None


class PrimaryCompetitionRef(BaseModel):
    """``{id, name}`` — a team's primary competition in search results."""

    id: int
    name: str


class HeadlineEntry(BaseModel):
    channel_id: int
    name: str
    access: Access | None
    satellite: SatelliteRef | None
    frequency: Frequency | None


class Broadcast(BaseModel):
    channel_count: int
    has_free: bool
    headline: list[HeadlineEntry] = Field(max_length=2)


# --- Matches ------------------------------------------------------------------


class MatchSummary(BaseModel):
    id: int
    sport: Sport
    kickoff_at: datetime | None
    time_tbd: bool
    match_date: date
    status: Status
    estimated: bool
    period: Period | None
    minute: str | None
    score: Score | None
    status_label: str | None
    competition: CompetitionRef
    home: TeamRef
    away: TeamRef
    broadcast: Broadcast
    commentator: CommentatorRef | None
    updated_at: datetime


# Defaults only spare the builders from passing None; the response schema still marks
# these fields required, since they are always present (null when empty).
_ALWAYS_PRESENT = ConfigDict(json_schema_serialization_defaults_required=True)


class BroadcastEntry(BaseModel):
    model_config = _ALWAYS_PRESENT

    kind: Literal["custom", "channel"]
    channel_id: int | None = None
    label: str
    logo: str | None
    access: Access | None = None
    satellite: SatelliteRef | None = None
    frequency: Frequency | None = None
    commentators: list[CommentatorRef] = Field(default_factory=list)


class CarriageEntry(BaseModel):
    model_config = _ALWAYS_PRESENT

    id: int
    kind: Kind
    name: str
    display_name: str | None
    logo: str | None
    category: Category | None
    satellite: SatelliteRef | None
    frequency: Frequency | None
    frequency_note: str | None
    access: Access | None
    provider: str | None
    package: str | None
    beam: Beam | None
    country: str | None
    frequency_changed_at: datetime | None
    commentators: list[CommentatorRef] = Field(default_factory=list)


class PlatformEntry(BaseModel):
    channel_id: int
    name: str
    country: str | None
    logo: str | None


class PlatformGroup(BaseModel):
    region: str
    items: list[PlatformEntry]


class MatchEvent(BaseModel):
    """A structured fact from the feed. Goal-type events are absent while their score is unconfirmed."""

    type: Literal["goal", "own_goal", "penalty", "missed_penalty", "red_card"]
    side: Literal["home", "away"]
    minute: str
    player: str | None


class LineupPlayer(BaseModel):
    name: str
    number: int | None
    position: str | None
    is_starter: bool


class LineupSide(BaseModel):
    formation: str | None
    players: list[LineupPlayer]


class MatchLineups(BaseModel):
    home: LineupSide | None
    away: LineupSide | None


class MatchDetail(MatchSummary):
    stadium: str | None
    local_broadcaster_eg: str | None
    broadcasts: list[BroadcastEntry]
    carriages: list[CarriageEntry]
    platforms: list[PlatformGroup]
    events: list[MatchEvent]
    lineups: MatchLineups | None
    feed_id: int | None


class LiveState(BaseModel):
    match_id: int
    status: Status
    estimated: bool
    period: Period | None
    minute: str | None
    score: Score | None
    # Rows of the timeline's own source, so a change in it means the timeline changed (R13).
    event_count: int = 0
    status_label: str | None
    status_updated_at: datetime | None


# --- Satellites and channels --------------------------------------------------


class Satellite(BaseModel):
    id: int
    slug: str
    name_ar: str
    name_en: str
    orbital_position: float | None
    kind: Kind
    logo: str | None
    channel_count: int
    best_frequency: Frequency | None
    worst_frequency: Frequency | None
    reception_url: str | None


class ChannelCarriage(BaseModel):
    id: int
    kind: Kind
    name: str
    display_name: str | None
    logo: str | None
    category: Category | None
    satellite: SatelliteRef | None
    frequency: Frequency | None
    frequency_note: str | None
    access: Access | None
    provider: str | None
    package: str | None
    beam: Beam | None
    country: str | None
    frequency_changed_at: datetime | None


class FrequencyChangeTuning(BaseModel):
    frequency_mhz: int
    polarization: Polarization
    symbol_rate: int


class FrequencyChange(BaseModel):
    """Stays empty until D6 fills it; the type is fixed now so the app's section can be tested."""

    old: FrequencyChangeTuning
    new: FrequencyChangeTuning
    detected_at: datetime


class ChannelDetail(ChannelCarriage):
    other_carriages: list[ChannelCarriage]
    upcoming_matches: list[MatchSummary]
    recent_frequency_changes: list[FrequencyChange]


# --- D7: the channel sync (contracts/public-api.md, research R1, R2) ----------------------------------

SYNC_PAGE_SIZE = 500
SYNC_CURSOR_MAX = 200


class SyncCarriage(BaseModel):
    """One dish carriage for the app's offline table: ``ChannelCarriage`` with ``satellite_id`` and no ``kind``."""

    model_config = ConfigDict(
        json_schema_extra={
            "examples": [
                {
                    "id": 5512,
                    "name": "beIN SPORTS 1 HD",
                    "display_name": "beIN SPORTS 1",
                    "logo": "https://media.example/c/1a.webp",
                    "category": "sports",
                    "satellite_id": 2,
                    "frequency": {"mhz": 11843, "pol": "H", "sr": 27500},
                    "frequency_note": None,
                    "access": "encrypted",
                    "provider": "beIN",
                    "package": None,
                    "beam": "wide",
                    "country": None,
                    "frequency_changed_at": "2026-10-20T09:00:00Z",
                }
            ]
        }
    )

    id: int
    name: str
    display_name: str | None
    logo: str | None
    category: Category | None
    satellite_id: int
    frequency: Frequency | None
    frequency_note: str | None
    access: Access | None
    provider: str | None
    package: str | None
    beam: Beam | None
    country: str | None
    frequency_changed_at: datetime | None


class ChannelSyncPage(BaseModel):
    """One page: upserts and deleted ids together are at most 500. ``reset`` is always false in a 200."""

    model_config = _ALWAYS_PRESENT

    upserts: list[SyncCarriage]
    deleted_ids: list[int]
    reset: Literal[False] = False


class SyncMeta(BaseModel):
    """``meta`` of ``/v1/channels/sync``: call again now with ``next_cursor`` while ``more``; store it after."""

    next_cursor: str
    more: bool


# --- D7: search (contracts/public-api.md, research R3) -------------------------------------------------

SEARCH_TYPES = ("team", "competition", "channel", "commentator", "satellite")
SEARCH_Q_MIN = 2
SEARCH_Q_MAX = 64
SEARCH_LIMIT_DEFAULT = 5
SEARCH_LIMIT_MAX = 20


class SearchHit(BaseModel):
    """``subtitle``: a team's main competition, a channel's satellite (or a platform's country), a satellite's
    Latin name; null otherwise. A channel hit names its representative carriage."""

    model_config = _ALWAYS_PRESENT

    id: int
    name: str
    logo: str | None = None
    subtitle: str | None = None


class SearchResults(BaseModel):
    """Every key is present; a type that wasn't asked for, or found nothing, is an empty list."""

    model_config = ConfigDict(
        json_schema_extra={
            "examples": [
                {
                    "teams": [{"id": 101, "name": "الأهلي", "logo": None, "subtitle": "الدوري المصري الممتاز"}],
                    "competitions": [],
                    "channels": [{"id": 5512, "name": "beIN SPORTS 1", "logo": None, "subtitle": "نايل سات"}],
                    "commentators": [],
                    "satellites": [],
                }
            ]
        }
    )

    teams: list[SearchHit]
    competitions: list[SearchHit]
    channels: list[SearchHit]
    commentators: list[SearchHit]
    satellites: list[SearchHit]


# --- D7: additive meta (contracts/public-api.md) -------------------------------------------------------


class SportCount(BaseModel):
    """One entry of ``/v1/matches``' ``meta.sports``: matches of that sport in the window (research R5)."""

    sport: Sport
    count: int


class MergedFromMeta(BaseModel):
    """``meta.merged_from`` on ``/v1/teams/{id}`` and ``/v1/channels/{id}``: the merged id that was asked for."""

    merged_from: int


# --- Catalog ------------------------------------------------------------------


class Competition(BaseModel):
    id: int
    sport: Sport
    name: str
    logo: str | None
    priority: int | None


class RightsHolderRef(NamedRef):
    """A rights holder on S8: where it can be received and how many competitions it carries."""

    satellites: list[SatelliteRef]
    competition_count: int


class CompetitionDetail(Competition):
    upcoming: list[MatchSummary]
    recent: list[MatchSummary]
    rights_holders: list[RightsHolderRef]


class TeamSearchItem(BaseModel):
    id: int
    sport: Sport
    name: str
    country: str | None
    logo: str | None
    primary_competition: PrimaryCompetitionRef | None


class TeamDetail(TeamSearchItem):
    stadium: str | None
    competitions: list[NamedRef]
    upcoming: list[MatchSummary]
    recent: list[MatchSummary]


RIGHTS_PREVIEW_MAX = 4


class RightsHolder(BaseModel):
    id: int
    name: str
    logo: str | None
    sort_order: int | None
    # D7 (S11, research R4): the first competitions in `sort_order`, how many in all, and the
    # carriages ("packages") it has.
    competitions_preview: list[NamedRef] = Field(max_length=RIGHTS_PREVIEW_MAX)
    competitions_count: int
    package_count: int


class RightsHolderFrequency(Frequency):
    is_primary: bool


class RightsHolderCarriage(BaseModel):
    id: int
    access: Access
    beam: Beam | None
    package: str | None  # D7 (research R4)
    satellites: list[SatelliteRef]
    frequencies: list[RightsHolderFrequency]


class RightsHolderDetail(RightsHolder):
    competitions: list[NamedRef]
    carriages: list[RightsHolderCarriage]


class CommentatorDetail(CommentatorRef):
    upcoming: list[MatchSummary]


class HealthStatus(BaseModel):
    db: Literal["ok"]
    redis: Literal["ok"]


# --- Devices and follows (D3, contracts/public-devices.md) --------------------


class NotificationType(StrEnum):
    """The seven types of SD §6.8; unknown types are refused (research R4)."""

    kickoff_reminder = "kickoff_reminder"
    goal = "goal"
    final_score = "final_score"
    match_started = "match_started"
    channels_updated = "channels_updated"
    frequency_changed = "frequency_changed"
    announcement = "announcement"


LeadMin = Literal[5, 15, 30, 60]


class NotificationPref(BaseModel):
    model_config = ConfigDict(extra="forbid")

    on: bool = True
    # Stored now, honoured from D8; only ``kickoff_reminder`` takes one (research R4).
    lead_min: LeadMin | None = None


# SD §6.8's defaults, filled on read for a device that never sent ``prefs``.
DEFAULT_PREFS: dict[NotificationType, NotificationPref] = {
    NotificationType.kickoff_reminder: NotificationPref(on=True, lead_min=15),
    NotificationType.goal: NotificationPref(on=True),
    NotificationType.final_score: NotificationPref(on=True),
    NotificationType.match_started: NotificationPref(on=False),
    NotificationType.channels_updated: NotificationPref(on=True),
    NotificationType.frequency_changed: NotificationPref(on=True),
    NotificationType.announcement: NotificationPref(on=True),
}


class NotificationPrefs(BaseModel):
    model_config = ConfigDict(extra="forbid")

    # Absent means on, so a document written before D6 keeps working (public-api, data-model).
    enabled: bool = True
    types: dict[NotificationType, NotificationPref] = Field(default_factory=dict)

    @classmethod
    def with_defaults(cls, stored: Any) -> NotificationPrefs:
        """The stored prefs, every missing type filled from the defaults."""
        types = dict(DEFAULT_PREFS)
        enabled = True
        if isinstance(stored, dict):
            # ``enabled`` is read on its own, so a flat document of types never swallows it.
            if isinstance(stored.get("enabled"), bool):
                enabled = stored["enabled"]
            incoming = stored["types"] if "types" in stored else {k: v for k, v in stored.items() if k != "enabled"}
            if isinstance(incoming, dict):
                for name, value in incoming.items():
                    try:
                        key = NotificationType(name)
                    except ValueError:  # a type this version doesn't know: ignored, never served
                        continue
                    types[key] = NotificationPref.model_validate(value)
        return cls(enabled=enabled, types=types)


class DeviceRegister(BaseModel):
    model_config = ConfigDict(
        extra="forbid",
        json_schema_extra={"examples": [{"install_id": "6f1c0b8e-2d3a-4c8b-9f0e-1a2b3c4d5e6f", "platform": "android"}]},
    )

    install_id: UUID
    platform: Literal["android", "ios", "web"]


class DeviceRegistered(BaseModel):
    model_config = ConfigDict(
        json_schema_extra={
            "examples": [{"device_id": 812, "device_token": "Q2hhbmdlTWUtNDMtY2hhcnMtYmFzZTY0dXJsLXRva2Vu"}]
        }
    )

    device_id: int
    device_token: str


def _check_tz(value: str | None) -> str | None:
    if value is None:
        return None
    try:
        ZoneInfo(value)
    except (ZoneInfoNotFoundError, ValueError):
        raise ValueError("not an IANA time zone name") from None
    return value


class DeviceUpdate(BaseModel):
    """Every field optional: an omitted field is unchanged, ``null`` clears it."""

    model_config = ConfigDict(
        extra="forbid",
        json_schema_extra={
            "examples": [
                {
                    "push_token": "fcm-token-example",
                    "app_version": "0.3.0+31",
                    "tz": "Africa/Cairo",
                    "locale": "ar-EG",
                    "satellite_ids": [3, 7],
                    "prefs": {"types": {"kickoff_reminder": {"on": True, "lead_min": 15}}},
                }
            ]
        },
    )

    push_token: Annotated[str | None, StringConstraints(min_length=1, max_length=4096)] = None
    app_version: Annotated[str | None, StringConstraints(max_length=32)] = None
    tz: Annotated[str | None, StringConstraints(max_length=64)] = None
    locale: Annotated[str | None, StringConstraints(max_length=16)] = None
    satellite_ids: Annotated[list[Annotated[int, Field(ge=1, le=2**63 - 1)]], Field(max_length=32)] | None = None
    prefs: NotificationPrefs | None = None

    @field_validator("push_token")
    @classmethod
    def _push_token_is_usable(cls, value: str | None) -> str | None:
        """An empty token is in every audience and makes FCM reject the whole page (B1-R1-1)."""
        if value is None:
            return None
        if not value.strip():
            raise ValueError("must be a non-empty push token")
        if "\x00" in value:
            raise ValueError("must not contain a NUL character")
        return value

    @field_validator("tz")
    @classmethod
    def _tz_is_iana(cls, value: str | None) -> str | None:
        if value is None:
            return None
        try:
            ZoneInfo(value)
        except (ZoneInfoNotFoundError, ValueError):
            raise ValueError("not an IANA time zone name") from None
        return value


class Device(BaseModel):
    """What the server stores, without the token or its hash (contracts/public-devices.md)."""

    model_config = ConfigDict(
        json_schema_extra={
            "examples": [
                {
                    "device_id": 812,
                    "platform": "android",
                    "app_version": "0.3.0+31",
                    "tz": "Africa/Cairo",
                    "locale": "ar-EG",
                    "satellite_ids": [3, 7],
                    "has_push_token": True,
                    "prefs": {"types": {}},
                }
            ]
        }
    )

    device_id: int
    platform: Literal["android", "ios", "web"]
    app_version: str | None
    tz: str | None
    locale: str | None
    satellite_ids: list[int]
    has_push_token: bool
    prefs: NotificationPrefs


class FollowSet(BaseModel):
    """The whole follow set: ≤ 500 ids in total, duplicates collapsed (research R5)."""

    model_config = ConfigDict(
        extra="forbid",
        json_schema_extra={
            "examples": [
                {"teams": [101, 205], "competitions": [12], "matches": [48213], "channels": [], "commentators": []}
            ]
        },
    )

    teams: list[int] = Field(default_factory=list)
    competitions: list[int] = Field(default_factory=list)
    matches: list[int] = Field(default_factory=list)
    channels: list[int] = Field(default_factory=list)
    commentators: list[int] = Field(default_factory=list)

    def collapsed(self) -> dict[str, list[int]]:
        """Each kind with duplicates removed, order kept."""
        return {kind: list(dict.fromkeys(getattr(self, kind))) for kind in FOLLOW_KINDS}

    def total(self) -> int:
        return sum(len(values) for values in self.collapsed().values())


FOLLOW_KINDS = ("teams", "competitions", "matches", "channels", "commentators")
