"""S11's additive rights-holder fields (T009, contracts/public-api.md, research R4)."""

from __future__ import annotations

import uuid

from sqlalchemy import update

from app.db.models import (
    Competition,
    DatasetVersion,
    MediaAsset,
    RightsHolder,
    RightsHolderCarriage,
    RightsHolderCarriageSatellite,
    RightsHolderCompetition,
    Satellite,
)


async def _logo(session) -> MediaAsset:
    tag = uuid.uuid4().hex
    asset = MediaAsset(
        sha256=tag * 2, kind="logo", path=f"logo/{tag[:2]}/{tag}.webp", mime="image/webp", bytes=10, width=8, height=8
    )
    session.add(asset)
    await session.flush()
    return asset


async def _holder(session, *, name: str, competitions: int, packages: list[str | None]) -> dict:
    """A holder with ``competitions`` competitions (priorities 1..n, so preview order is known) on one satellite."""
    satellite = Satellite(slug=f"rh-{name.lower()}", name_en=f"RH {name}", name_ar=f"قمر {name}", orbital_position=11.5)
    holder = RightsHolder(name=name, sort_order=-1)
    session.add_all([satellite, holder])
    await session.flush()
    logo = await _logo(session)
    comps = []
    for index in range(competitions):
        comp = Competition(
            name=f"بطولة {name} {index}",
            priority=competitions - index,  # reversed, so the preview is ordered by priority, not by insertion
            logo_asset_id=logo.id if index % 2 == 0 else None,
        )
        session.add(comp)
        await session.flush()
        session.add(RightsHolderCompetition(rights_holder_id=holder.id, competition_id=comp.id))
        comps.append(comp)
    for position, package in enumerate(packages, start=1):
        carriage = RightsHolderCarriage(
            rights_holder_id=holder.id, position=position, access="encrypted", beam="wide", package=package
        )
        session.add(carriage)
        await session.flush()
        session.add(RightsHolderCarriageSatellite(carriage_id=carriage.id, satellite_id=satellite.id))
    await session.flush()
    ordered = sorted(comps, key=lambda c: (c.priority, c.name, c.id))
    return {"holder": holder, "satellite": satellite, "competitions": ordered}


def _by_id(body: dict) -> dict[int, dict]:
    return {row["id"]: row for row in body["data"]}


async def test_the_list_carries_the_preview_and_both_counts(public_client, session):
    big = await _holder(session, name="Alpha", competitions=6, packages=["باقة 1", None, "باقة 3"])
    small = await _holder(session, name="Beta", competitions=1, packages=[])

    response = await public_client.get("/v1/rights-holders")
    assert response.status_code == 200, response.text
    rows = _by_id(response.json())

    first = rows[big["holder"].id]
    assert first["competitions_count"] == 6
    assert first["package_count"] == 3
    preview = first["competitions_preview"]
    assert [c["id"] for c in preview] == [c.id for c in big["competitions"][:4]]
    assert set(preview[0]) == {"id", "name", "logo"}
    with_logo = [c for c in preview if c["logo"] is not None]
    assert with_logo and all(c["logo"].startswith("https://media.example/") for c in with_logo)

    second = rows[small["holder"].id]
    assert second["competitions_count"] == 1
    assert second["package_count"] == 0
    assert [c["id"] for c in second["competitions_preview"]] == [small["competitions"][0].id]


async def test_a_holder_with_nothing_has_empty_preview_and_zero_counts(public_client, session):
    holder = RightsHolder(name="Empty holder")
    session.add(holder)
    await session.flush()

    rows = _by_id((await public_client.get("/v1/rights-holders")).json())
    assert rows[holder.id]["competitions_preview"] == []
    assert rows[holder.id]["competitions_count"] == 0
    assert rows[holder.id]["package_count"] == 0


async def test_both_filters_keep_the_full_counts(public_client, session):
    big = await _holder(session, name="Gamma", competitions=5, packages=["باقة", "باقة 2"])
    holder_id = big["holder"].id

    by_satellite = _by_id(
        (await public_client.get("/v1/rights-holders", params={"satellite_id": big["satellite"].id})).json()
    )
    by_competition = _by_id(
        (await public_client.get("/v1/rights-holders", params={"competition_id": big["competitions"][-1].id})).json()
    )

    for rows in (by_satellite, by_competition):
        assert set(rows) == {holder_id}
        assert rows[holder_id]["competitions_count"] == 5
        assert rows[holder_id]["package_count"] == 2
        assert len(rows[holder_id]["competitions_preview"]) == 4


async def test_the_detail_carries_the_fields_and_each_carriage_package(public_client, session):
    big = await _holder(session, name="Delta", competitions=2, packages=["باقة الرياضة", None])

    response = await public_client.get(f"/v1/rights-holders/{big['holder'].id}")
    assert response.status_code == 200, response.text
    body = response.json()["data"]
    assert body["competitions_count"] == 2
    assert body["package_count"] == 2
    assert [c["id"] for c in body["competitions_preview"]] == [c.id for c in big["competitions"]]
    assert [c["package"] for c in body["carriages"]] == ["باقة الرياضة", None]


async def test_the_list_runs_a_fixed_number_of_queries(public_client, session, db_connection):
    """No N+1: the query count doesn't grow with the number of holders."""
    from sqlalchemy import event

    async def count_queries() -> int:
        # A new dataset version, so the response cache misses and the list is really read.
        await session.execute(
            update(DatasetVersion)
            .where(DatasetVersion.name == "rights_holders")
            .values(version=DatasetVersion.version + 1)
        )
        await session.flush()
        statements: list[str] = []

        def before(conn, cursor, statement, *args):  # noqa: ARG001
            statements.append(statement)

        sync_engine = db_connection.sync_engine
        event.listen(sync_engine, "before_cursor_execute", before)
        try:
            response = await public_client.get("/v1/rights-holders")
            assert response.status_code == 200
        finally:
            event.remove(sync_engine, "before_cursor_execute", before)
        return len(statements)

    await _holder(session, name="Eps", competitions=3, packages=["a"])
    few = await count_queries()
    for tag in ("Zeta", "Eta", "Theta"):
        await _holder(session, name=tag, competitions=3, packages=["a", "b"])
    many = await count_queries()
    assert many == few
