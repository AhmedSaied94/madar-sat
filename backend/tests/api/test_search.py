"""``GET /v1/search``: normalization, the 50-name test, ranking, exclusions and the cache (D7 T008).

contracts/public-api.md "GET /v1/search", research R3, spec FR-020–FR-024 and SC-002.
"""

from __future__ import annotations

import re

import pytest
from sqlalchemy import func, select, update

from app.db.models import (
    Channel,
    ChannelAlias,
    Commentator,
    Competition,
    CompetitionAlias,
    DatasetVersion,
    HiddenChannelName,
    Satellite,
    Team,
    TeamAlias,
)
from app.domain.arabic import ar_normalize
from app.services import search as search_service
from tests.unit.test_arabic import RULES

GROUPS = ("teams", "competitions", "channels", "commentators", "satellites")
TYPE_OF_GROUP = {
    "teams": "team",
    "competitions": "competition",
    "channels": "channel",
    "commentators": "commentator",
    "satellites": "satellite",
}

# Names added to the committed fixture's for the 50-name test. Teams, competitions, channels and
# satellites are public names; the commentators are invented.
SEEDED_TEAMS = [
    "الإسماعيلي",
    "الاتحاد السكندري",
    "المصري البورسعيدي",
    "بيراميدز",
    "إنبي",
    "الجونة",
    "طلائع الجيش",
    "الهلال",
    "النصر",
    "الأهلي السعودي",
    "الوداد الرياضي",
    "الرجاء البيضاوي",
    "الترجي الرياضي",
    "النجم الساحلي",
    "المقاولون العرب",
    "غزل المحلة",
]
SEEDED_COMPETITIONS = [
    "دوري أبطال أفريقيا",
    "كأس الكونفدرالية الأفريقية",
    "دوري أبطال آسيا",
    "كأس مصر",
    "كأس الرابطة المصرية",
    "الدوري الإسباني",
    "دوري روشن السعودي",
    "كأس العالم للأندية",
    "كأس أمم أفريقيا",
]
SEEDED_CHANNELS = [
    "أبوظبي الرياضية",
    "دبي الرياضية",
    "السعودية الرياضية",
    "الكأس 1",
    "أون تايم سبورتس 2",
    "beIN SPORTS 1 HD",
]
SEEDED_COMMENTATORS = ["مؤمن السيد", "يحيى عبد الرؤوف", "هانئ الجمال", "علاء مصطفى", "أسامة فؤاد"]


async def _search(client, query: str, **params):
    return await client.get("/v1/search", params={"q": query, **params})


async def _bump(session) -> None:
    """New rows after a first read: move the versions so the next read isn't served from the cache."""
    await session.execute(update(DatasetVersion).values(version=DatasetVersion.version + 1))


async def _nilesat(session) -> Satellite:
    return (await session.execute(select(Satellite).order_by(Satellite.id).limit(1))).scalar_one()


async def _second_satellite(session) -> Satellite:
    return (await session.execute(select(Satellite).order_by(Satellite.id).offset(1).limit(1))).scalar_one()


_FREQ = iter(range(10_800, 12_700, 7))


def _carriage(name: str, satellite_id: int, **fields) -> Channel:
    return Channel(
        kind="satellite",
        name=name,
        satellite_id=satellite_id,
        access="free",
        frequency_mhz=next(_FREQ),
        polarization="H",
        symbol_rate=27500,
        **fields,
    )


async def _seed_sample(session) -> None:
    sat = await _nilesat(session)
    session.add_all(Team(name=name) for name in SEEDED_TEAMS)
    session.add_all(Competition(name=name) for name in SEEDED_COMPETITIONS)
    session.add_all(_carriage(name, sat.id) for name in SEEDED_CHANNELS)
    session.add_all(Commentator(name=name) for name in SEEDED_COMMENTATORS)
    await session.flush()


async def _sample(session) -> list[tuple[str, str]]:
    """``(group, name)`` for every visible name of the five types, fixture and seeded."""
    hidden = select(HiddenChannelName.name)
    sample: list[tuple[str, str]] = []
    sample += [("teams", n) for n in (await session.execute(select(Team.name).order_by(Team.id))).scalars()]
    sample += [
        ("competitions", n)
        for n in (
            await session.execute(
                select(Competition.name).where(Competition.sport == "football").order_by(Competition.id)
            )
        ).scalars()
    ]
    sample += [
        ("channels", n)
        for n in (
            await session.execute(
                select(Channel.name)
                .where(
                    Channel.deleted_at.is_(None),
                    Channel.placeholder_source.is_(None),
                    Channel.name_norm.not_in(hidden),
                    func.ar_normalize(func.coalesce(Channel.display_name, "")).not_in(hidden),
                )
                .order_by(Channel.id)
            )
        ).scalars()
    ]
    sample += [("commentators", n) for n in (await session.execute(select(Commentator.name))).scalars()]
    sample += [("satellites", n) for n in (await session.execute(select(Satellite.name_ar))).scalars()]
    return list(dict.fromkeys(sample))


_HAMZA = "أإآٱ"


def _variants(name: str) -> list[str]:
    """Each SD §6.2.4 spelling of ``name`` a fan might type, other than the stored one."""
    letters = re.compile(r"([\u0621-\u064a])")
    out = [
        re.sub(f"[{_HAMZA}]", "ا", name),  # hamza dropped
        re.sub(f"[{_HAMZA}ا]", "أ", name),  # every alef with hamza above
        re.sub(f"[{_HAMZA}ا]", "إ", name),  # …below
        re.sub(f"[{_HAMZA}ا]", "آ", name),  # …madda
        re.sub(f"[{_HAMZA}ا]", "ٱ", name),  # …wasla
        name.replace("ى", "ي"),
        name.replace("ي", "ى"),
        name.replace("ي", "ئ"),
        name.replace("ئ", "ي"),
        name.replace("ؤ", "و"),
        name.replace("و", "ؤ"),
        name.replace("ة", "ه"),
        name.replace("ه", "ة"),
        letters.sub("\\1\u064e", name),  # a fatha on every letter
        letters.sub("\\1\u0651", name, count=2),  # shadda
        re.sub(r"(\w)", "\\1ـ", name, count=1),  # tatweel
        f"«{name}»",
        name.replace(" ", " - "),
        f"{name}!",
        name.upper(),
        name.lower(),
        name.swapcase(),
    ]
    return [v for v in dict.fromkeys(out) if v != name]


# --- Normalization ----------------------------------------------------------------------------------


@pytest.mark.parametrize(("rule", "raw", "expected"), RULES, ids=[rule for rule, _, _ in RULES])
async def test_the_sql_function_is_the_python_twin(session, rule, raw, expected):
    sql = await session.scalar(select(func.ar_normalize(raw)))
    assert sql == expected == ar_normalize(raw)


async def _first_hits(session, query: str, group: str) -> list[int]:
    results = await search_service.search(session, query, types=(TYPE_OF_GROUP[group],), limit=5)
    return [hit.id for hit in getattr(results, group)]


async def test_fifty_names_give_the_same_first_hit_for_every_variant(loaded_snapshot, session):
    """SC-002: every SD §6.2.4 variant of a name finds what the plain form finds.

    The service is called directly: over HTTP every variant shares the plain form's cache entry,
    which is the point of the normalized key, but would leave the query itself untested.
    """
    await _seed_sample(session)
    sample = await _sample(session)
    assert len(sample) >= 50
    assert {group for group, _ in sample} == set(GROUPS)

    failures: list[str] = []
    checked = 0
    for group, name in sample:
        plain = await _first_hits(session, name, group)
        assert plain, f"{group}: {name!r} finds nothing"
        for variant in _variants(name):
            checked += 1
            hits = await _first_hits(session, variant, group)
            if hits[:1] != plain[:1]:
                failures.append(f"{group}: {variant!r} (for {name!r}) → {hits[:1]}, plain {plain[:1]}")
    assert not failures, "\n".join(failures)
    assert checked > 500


async def test_a_letter_variant_in_the_query_finds_the_plain_name(public_client):
    hits = (await _search(public_client, "الاهلى")).json()["data"]["teams"]
    assert hits and hits[0]["name"] == "الأهلي"


async def test_one_missing_letter_still_finds_the_team(public_client):
    hits = (await _search(public_client, "الزملك")).json()["data"]["teams"]
    assert "الزمالك" in [hit["name"] for hit in hits]


@pytest.mark.parametrize(
    ("typed", "stored"),
    [("بيرميدز", "بيراميدز"), ("الاسماعلي", "الإسماعيلي"), ("النصز", "النصر"), ("الترجى", "الترجي الرياضي")],
)
async def test_one_wrong_letter_still_finds_the_team(public_client, session, typed, stored):
    team = Team(name=stored)
    session.add(team)
    await session.flush()

    hits = (await _search(public_client, typed, types="team")).json()["data"]["teams"]

    assert team.id in [hit["id"] for hit in hits]


@pytest.mark.parametrize(
    ("typed", "other"),
    [("الاهلي", "الاتحاد السكندري"), ("ريال مدريد", "ريال سوسيداد"), ("الزمالك", "الأهلي السعودي")],
)
async def test_a_name_sharing_only_some_letters_is_not_a_hit(public_client, session, typed, other):
    team = Team(name=other)
    session.add(team)
    await session.flush()

    hits = (await _search(public_client, typed, types="team")).json()["data"]["teams"]

    assert team.id not in [hit["id"] for hit in hits]


def test_the_threshold_is_the_tuned_constant():
    assert search_service.WORD_SIMILARITY_THRESHOLD == 0.5


async def test_ta_marbuta_typed_as_ha_finds_the_channel(public_client):
    hits = (await _search(public_client, "قناه")).json()["data"]["channels"]
    assert hits
    assert all(hit["name"].startswith("قناة") for hit in hits[:3]), hits


async def test_latin_names_match_whatever_the_case(public_client, session):
    sat = await _nilesat(session)
    channel = _carriage("beIN SPORTS 1 HD", sat.id)
    session.add(channel)
    await session.flush()

    for query in ("beIN", "BEIN", "bein sports 1"):
        hits = (await _search(public_client, query, types="channel")).json()["data"]["channels"]
        assert channel.id in [hit["id"] for hit in hits], query


# --- Groups, order and limits ----------------------------------------------------------------------


async def test_every_group_is_present_and_types_limits_them(public_client):
    everything = (await _search(public_client, "الأهلي")).json()
    assert everything["success"] is True
    assert set(everything["data"]) == set(GROUPS)

    only_teams = (await _search(public_client, "الأهلي", types="team")).json()["data"]
    assert only_teams["teams"]
    assert all(only_teams[group] == [] for group in GROUPS if group != "teams")

    two = (await _search(public_client, "نايل", types="satellite,channel")).json()["data"]
    assert two["satellites"]
    assert two["teams"] == two["competitions"] == two["commentators"] == []


async def test_exact_then_prefix_then_similarity_then_id(public_client, session):
    names = {
        "similar_b": "فريق ترتيب البحث",
        "prefix": "ترتيب البحث الثاني",
        "similar_a": "نادي ترتيب البحث",
        "exact": "ترتيب البحث",
    }
    teams = {key: Team(name=name) for key, name in names.items()}
    session.add_all(teams.values())
    await session.flush()

    hits = (await _search(public_client, "ترتيب البحث", types="team")).json()["data"]["teams"]
    ids = [hit["id"] for hit in hits]

    similar = sorted([teams["similar_a"].id, teams["similar_b"].id])
    assert ids[:4] == [teams["exact"].id, teams["prefix"].id, *similar]


async def test_five_per_type_by_default_and_up_to_twenty_with_types(public_client, session):
    session.add_all(Team(name=f"فريق الحد {n}") for n in range(25))
    await session.flush()

    default = (await _search(public_client, "فريق الحد")).json()["data"]["teams"]
    narrowed = (await _search(public_client, "فريق الحد", types="team", limit=20)).json()["data"]["teams"]
    three = (await _search(public_client, "فريق الحد", limit=3)).json()["data"]["teams"]

    assert len(default) == 5
    assert len(narrowed) == 20
    assert len(three) == 3


@pytest.mark.parametrize(
    "params",
    [
        {"limit": "6"},  # more than 5 needs `types`
        {"types": "team", "limit": "21"},
        {"limit": "0"},
        {"types": "team,player"},
        {"types": ""},
        {"types": ","},
    ],
)
async def test_bad_types_and_limits_are_validation_errors(public_client, params):
    response = await _search(public_client, "الأهلي", **params)
    assert response.status_code == 422
    assert response.json()["error"]["code"] == "validation_error"


@pytest.mark.parametrize(
    "query",
    ["أ", "a", "ـأـ", "   ", "!!!", "؟،؛", "ب" * 65, "ab " * 22, "", "بَ" * 129, "ب" * 400],
    ids=[
        "one-arabic",
        "one-latin",
        "one-after-tatweel",
        "spaces",
        "punctuation",
        "arabic-punctuation",
        "65",
        "65-words",
        "empty",
        "258-typed",
        "400-typed",
    ],
)
async def test_a_query_outside_2_to_64_once_normalized_is_refused(public_client, query):
    response = await _search(public_client, query)
    assert response.status_code == 422
    body = response.json()
    assert body["error"]["code"] == "search_query_invalid"
    assert body["data"] is None


async def test_the_length_rule_counts_the_normalized_query(public_client):
    # 64 letters with a fatha on each: 128 characters typed, 64 once normalized.
    response = await _search(public_client, "بَ" * 64)
    assert response.status_code == 200


async def test_a_missing_query_is_a_validation_error(public_client):
    response = await public_client.get("/v1/search")
    assert response.status_code == 422
    assert response.json()["error"]["code"] == "validation_error"


async def test_a_nul_in_the_query_is_refused(public_client):
    response = await _search(public_client, "الأهلي\x00")
    assert response.status_code == 422


# --- Exclusions, aliases and merged ids --------------------------------------------------------------


async def test_hidden_placeholder_and_deleted_channels_are_not_found(public_client, session, frozen_now):
    sat = await _nilesat(session)
    session.add(HiddenChannelName(name=ar_normalize("قناة مستبعدة مخفية")))
    rows = {
        "hidden_name": _carriage("قناة مستبعدة مخفية", sat.id),
        "hidden_display": _carriage("قناة مستبعدة بعرض", sat.id, display_name="قناة مستبعدة مخفية"),
        "placeholder": _carriage("قناة مستبعدة مؤقتة", sat.id, placeholder_source="livesoccertv"),
        "deleted": _carriage("قناة مستبعدة محذوفة", sat.id, deleted_at=frozen_now),
        "visible": _carriage("قناة مستبعدة ظاهرة", sat.id),
    }
    session.add_all(rows.values())
    await session.flush()

    hits = (await _search(public_client, "قناة مستبعدة", types="channel")).json()["data"]["channels"]

    assert [hit["id"] for hit in hits] == [rows["visible"].id]


async def test_the_fixtures_hidden_name_is_not_found(public_client):
    hits = (await _search(public_client, "beIN SPORTS EN 1", types="channel")).json()["data"]["channels"]
    assert "beIN SPORTS EN 1" not in [hit["name"] for hit in hits]


async def test_other_sport_competitions_and_teams_are_not_found(public_client, session):
    session.add_all(
        [
            Competition(name="دوري السلة المستبعد", sport="basketball"),
            Competition(name="دوري الكرة المستبعد", sport="football"),
            Team(name="فريق السلة المستبعد", sport="basketball"),
        ]
    )
    await session.flush()

    data = (await _search(public_client, "المستبعد")).json()["data"]

    assert [hit["name"] for hit in data["competitions"]] == ["دوري الكرة المستبعد"]
    assert data["teams"] == []


async def test_an_alias_finds_its_team_once(public_client, session):
    team = Team(name="نادي الاسم الرسمي")
    session.add(team)
    await session.flush()
    session.add_all(
        [
            TeamAlias(source="manual", alias_norm=ar_normalize("الاسم الشعبي"), competition_norm="", team_id=team.id),
            TeamAlias(
                source="ysscores", alias_norm=ar_normalize("الاسم الشعبي للنادي"), competition_norm="", team_id=team.id
            ),
        ]
    )
    await session.flush()

    by_alias = (await _search(public_client, "الاسم الشعبي", types="team")).json()["data"]["teams"]
    by_both = (await _search(public_client, "الاسم", types="team")).json()["data"]["teams"]

    assert [hit["id"] for hit in by_alias] == [team.id]
    assert by_alias[0]["name"] == "نادي الاسم الرسمي"
    assert [hit["id"] for hit in by_both].count(team.id) == 1


async def test_a_merged_teams_old_name_finds_the_survivor(public_client, session):
    survivor = Team(name="الناجي من الدمج")
    session.add(survivor)
    await session.flush()
    # What a merge leaves behind: the duplicate is gone and its name is the survivor's alias (R6).
    session.add(
        TeamAlias(source="manual", alias_norm=ar_normalize("المكرر المدموج"), competition_norm="", team_id=survivor.id)
    )
    await session.flush()

    hits = (await _search(public_client, "المكرر المدموج", types="team")).json()["data"]["teams"]

    assert [hit["id"] for hit in hits] == [survivor.id]


async def test_a_merged_channels_old_name_finds_the_survivor(public_client, session, frozen_now):
    sat = await _nilesat(session)
    survivor = _carriage("قناة الناجية", sat.id)
    duplicate = _carriage("قناة مدموجة قديمة", sat.id, deleted_at=frozen_now)
    session.add_all([survivor, duplicate])
    await session.flush()
    session.add(ChannelAlias(source="manual", alias_norm=duplicate.name_norm, channel_id=survivor.id))
    await session.flush()

    hits = (await _search(public_client, "قناة مدموجة قديمة", types="channel")).json()["data"]["channels"]

    assert [hit["id"] for hit in hits] == [survivor.id]


async def test_a_competition_alias_finds_the_competition(public_client, session):
    competition = Competition(name="بطولة الاسم الطويل")
    session.add(competition)
    await session.flush()
    session.add(
        CompetitionAlias(source="manual", alias_norm=ar_normalize("البطولة المختصرة"), competition_id=competition.id)
    )
    await session.flush()

    hits = (await _search(public_client, "البطولة المختصرة", types="competition")).json()["data"]["competitions"]

    assert [hit["id"] for hit in hits] == [competition.id]


# --- Channel de-duplication and subtitles ----------------------------------------------------------


async def test_carriages_of_one_channel_are_one_hit_naming_the_representative(public_client, session):
    first, second = await _nilesat(session), await _second_satellite(session)
    rows = {
        "late": _carriage("قناة متعددة الأقمار", first.id, sort_order=9),
        "early": _carriage("قناة متعددة الأقمار", second.id, sort_order=1),
        "shown": _carriage("قناة متعددة الأقمار", first.id, sort_order=20, show_in_match=True),
        "platform": Channel(kind="platform", name="قناة متعددة الأقمار", country="مصر"),
    }
    session.add_all(rows.values())
    await session.flush()

    hits = (await _search(public_client, "قناة متعددة الأقمار", types="channel")).json()["data"]["channels"]

    assert len(hits) == 1
    assert hits[0]["id"] == rows["shown"].id
    assert hits[0]["subtitle"] == first.name_ar


async def test_without_show_in_match_the_lowest_sort_order_represents(public_client, session):
    first, second = await _nilesat(session), await _second_satellite(session)
    late = _carriage("قناة الترتيب الأدنى", first.id, sort_order=9)
    early = _carriage("قناة الترتيب الأدنى", second.id, sort_order=1)
    session.add_all([late, early])
    await session.flush()

    hits = (await _search(public_client, "قناة الترتيب الأدنى", types="channel")).json()["data"]["channels"]

    assert [(hit["id"], hit["subtitle"]) for hit in hits] == [(early.id, second.name_ar)]


async def test_a_channel_hit_carries_the_name_it_matched(public_client, session):
    sat = await _nilesat(session)
    channel = _carriage("قناة الاسم المخزن HD", sat.id, display_name="الاسم المعروض")
    session.add(channel)
    await session.flush()

    hits = (await _search(public_client, "قناة الاسم المخزن", types="channel")).json()["data"]["channels"]

    assert (hits[0]["id"], hits[0]["name"]) == (channel.id, "قناة الاسم المخزن HD")


async def test_a_platform_only_channel_is_subtitled_with_its_country(public_client, session):
    platform = Channel(kind="platform", name="منصة البحث الوحيدة", country="السعودية")
    session.add(platform)
    await session.flush()

    hits = (await _search(public_client, "منصة البحث الوحيدة", types="channel")).json()["data"]["channels"]

    assert [(hit["id"], hit["subtitle"]) for hit in hits] == [(platform.id, "السعودية")]


async def test_each_type_has_its_subtitle(public_client, session):
    league = Competition(name="دوري العناوين الفرعية")
    session.add(league)
    await session.flush()
    team = Team(name="فريق العناوين الفرعية", primary_competition_id=league.id)
    session.add_all([team, Commentator(name="معلق العناوين الفرعية")])
    await session.flush()

    data = (await _search(public_client, "العناوين الفرعية")).json()["data"]
    satellites = (await _search(public_client, "نايل سات", types="satellite")).json()["data"]["satellites"]

    assert data["teams"][0] == {"id": team.id, "name": "فريق العناوين الفرعية", "logo": None, "subtitle": league.name}
    assert data["competitions"][0]["subtitle"] is None
    assert data["commentators"][0]["subtitle"] is None
    assert data["commentators"][0]["name"] == "معلق العناوين الفرعية"
    assert satellites[0]["name"] == "نايل سات"
    assert satellites[0]["subtitle"] == "Nilesat 7.0W"


async def test_a_satellite_is_found_by_its_latin_name(public_client):
    hits = (await _search(public_client, "nilesat", types="satellite")).json()["data"]["satellites"]
    assert [hit["name"] for hit in hits][:1] == ["نايل سات"]


# --- Cache and rate limit ----------------------------------------------------------------------------


async def test_spellings_that_normalize_alike_share_one_etag_and_one_entry(public_client, redis_client, monkeypatch):
    first = await _search(public_client, "الأهلي")
    assert first.status_code == 200
    etag = first.headers["etag"]
    assert await redis_client.exists(f"rc:{etag}")

    async def boom(*args, **kwargs):
        raise AssertionError("the search ran on a cache hit")

    monkeypatch.setattr(search_service, "search", boom)
    second = await _search(public_client, "الاهلي")
    third = await public_client.get("/v1/search", params={"q": "الأهلي"}, headers={"If-None-Match": etag})

    assert second.status_code == 200
    assert second.headers["etag"] == etag
    assert second.json() == first.json()
    assert third.status_code == 304


async def test_types_in_any_order_share_one_etag(public_client):
    a = await _search(public_client, "الأهلي", types="team,channel")
    b = await _search(public_client, "الأهلي", types="channel,team,channel")
    c = await _search(public_client, "الأهلي", types="team")
    assert a.headers["etag"] == b.headers["etag"] != c.headers["etag"]


async def test_a_bumped_dataset_changes_the_etag(public_client, session):
    first = await _search(public_client, "فريق جديد بعد القراءة", types="team")
    session.add(Team(name="فريق جديد بعد القراءة"))
    await session.flush()
    await _bump(session)

    second = await _search(public_client, "فريق جديد بعد القراءة", types="team")

    assert second.headers["etag"] != first.headers["etag"]
    assert [hit["name"] for hit in second.json()["data"]["teams"]] == ["فريق جديد بعد القراءة"]


def test_search_is_rate_limited_like_every_v1_read():
    """The route carries the `/v1` limiter (FR-023). Checked on the route itself: counting 429s would race
    with other test runs that share the Redis server and clear its `rl:` keys."""
    from fastapi.routing import iter_route_contexts

    from app.api.ratelimit import rate_limit
    from app.public import app

    route = next(c for c in iter_route_contexts(app.routes) if c.path_format == "/v1/search")
    calls = [dependency.call for dependency in route.dependant.dependencies]  # type: ignore[attr-defined]
    assert rate_limit in calls
    assert calls.index(rate_limit) == 0  # before the ETag, so a cache hit still counts
