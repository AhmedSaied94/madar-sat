"""Revision 0010: the sync cursor, search, merges, retired sources and the bridge diff (T006, data-model)."""

from __future__ import annotations

from pathlib import Path

import psycopg
import pytest
from alembic.config import Config
from sqlalchemy import text

from alembic import command

SERVED_COLUMNS = {
    "name": "'renamed'",
    "display_name": "'shown'",
    "category": "'entertainment'",
    "frequency_mhz": "frequency_mhz + 1",
    "polarization": "'V'",
    "symbol_rate": "symbol_rate + 1",
    "frequency_note": "'note'",
    "access": "'free'",
    "provider": "'provider'",
    "package": "'package'",
    "beam": "'narrow'",
    "country": "'مصر'",
    "frequency_changed_at": "now()",
    "deleted_at": "now()",
}
UNSERVED_COLUMNS = {"sort_order": "42", "show_in_match": "NOT show_in_match", "locked_fields": "'{name}'"}


def _alembic(url: str) -> Config:
    cfg = Config("alembic.ini")
    cfg.set_main_option("sqlalchemy.url", url.replace("postgresql://", "postgresql+psycopg://").replace("%", "%%"))
    return cfg


def _column(conn: psycopg.Connection, table: str, column: str) -> tuple[str, str, str | None, str] | None:
    row = conn.execute(
        "SELECT data_type, is_nullable, column_default, coalesce(generation_expression, '') "
        "FROM information_schema.columns WHERE table_schema = 'public' AND table_name = %s AND column_name = %s",
        (table, column),
    ).fetchone()
    return None if row is None else (row[0], row[1], row[2], row[3])


def _tables(conn: psycopg.Connection) -> set[str]:
    return {
        row[0] for row in conn.execute("SELECT table_name FROM information_schema.tables WHERE table_schema = 'public'")
    }


def _indexes(conn: psycopg.Connection) -> dict[str, str]:
    return {
        row[0]: row[1] for row in conn.execute("SELECT indexname, indexdef FROM pg_indexes WHERE schemaname = 'public'")
    }


def _constraints(conn: psycopg.Connection, table: str) -> dict[str, str]:
    rows = conn.execute(
        "SELECT conname, pg_get_constraintdef(oid) FROM pg_constraint WHERE conrelid = %s::regclass", (table,)
    ).fetchall()
    return {row[0]: row[1] for row in rows}


def _seed_satellite_channel(conn: psycopg.Connection) -> int:
    conn.execute(
        "INSERT INTO satellites (slug, name_en, name_ar, orbital_position) "
        "VALUES ('nilesat', 'Nilesat', 'نايل سات', 7.0)"
    )
    return int(
        conn.execute(
            "INSERT INTO channels (kind, name, satellite_id, access, frequency_mhz, polarization, symbol_rate) "
            "SELECT 'satellite', 'beIN SPORTS 1', id, 'encrypted', 11843, 'H', 27500 FROM satellites RETURNING id"
        ).fetchone()[0]
    )


def _sync_xid(conn: psycopg.Connection, channel_id: int) -> int:
    return int(conn.execute("SELECT sync_xid::text::bigint FROM channels WHERE id = %s", (channel_id,)).fetchone()[0])


def test_upgrade_adds_every_column_table_and_index(empty_database):
    command.upgrade(_alembic(empty_database), "head")

    with psycopg.connect(empty_database) as conn:
        sync_xid = _column(conn, "channels", "sync_xid")
        name_norm = _column(conn, "satellites", "name_norm")
        retired = _column(conn, "sources", "retired_at")
        tables = _tables(conn)
        indexes = _indexes(conn)
        merged = _constraints(conn, "merged_entities")
        merged_cols = {
            name: _column(conn, "merged_entities", name)
            for name in ("entity", "old_id", "survivor_id", "merged_by", "merged_at")
        }
        report_cols = {
            name: _column(conn, "bridge_diff_reports", name)
            for name in ("day", "clean", "counts", "gaps", "explained", "created_at")
        }
        report = _constraints(conn, "bridge_diff_reports")
        triggers = {
            row[0]
            for row in conn.execute(
                "SELECT tgname FROM pg_trigger WHERE tgrelid = 'channels'::regclass AND NOT tgisinternal"
            )
        }

    assert sync_xid is not None
    assert sync_xid[:2] == ("xid8", "NO")
    assert "pg_current_xact_id()" in (sync_xid[2] or "")
    assert "channels_sync_idx" in indexes
    assert "(sync_xid, id)" in indexes["channels_sync_idx"]
    assert "channels_set_sync_xid" in triggers

    assert name_norm is not None
    assert name_norm[0] == "text"
    assert "ar_normalize" in name_norm[3]
    assert "name_ar" in name_norm[3] and "name_en" in name_norm[3]

    for table in ("team_aliases", "competition_aliases", "channel_aliases"):
        trgm = [d for d in indexes.values() if f" ON public.{table} USING gin (alias_norm gin_trgm_ops)" in d]
        assert trgm, table

    assert {"merged_entities", "bridge_diff_reports"} <= tables
    assert retired == ("timestamp with time zone", "YES", None, "")

    assert merged_cols["entity"][:2] == ("text", "NO")
    assert merged_cols["old_id"][:2] == ("bigint", "NO")
    assert merged_cols["survivor_id"][:2] == ("bigint", "NO")
    assert merged_cols["merged_by"][:2] == ("bigint", "YES")
    assert merged_cols["merged_at"][:2] == ("timestamp with time zone", "NO")
    definitions = list(merged.values())
    assert "PRIMARY KEY (entity, old_id)" in definitions
    assert any("'team'" in d and "'channel'" in d and d.startswith("CHECK") for d in definitions)
    foreign = [d for d in definitions if d.startswith("FOREIGN KEY")]
    assert foreign == ["FOREIGN KEY (merged_by) REFERENCES admin_users(id) ON DELETE SET NULL"]

    assert report_cols["day"][:2] == ("date", "NO")
    for name in ("clean", "counts", "gaps", "explained", "created_at"):
        assert report_cols[name][1] == "NO", name
    assert report_cols["counts"][0] == "jsonb"
    assert "PRIMARY KEY (day)" in report.values()


def test_existing_channels_are_backfilled(empty_database):
    cfg = _alembic(empty_database)
    command.upgrade(cfg, "0009")
    with psycopg.connect(empty_database, autocommit=True) as conn:
        _seed_satellite_channel(conn)
        conn.execute("INSERT INTO channels (kind, name, country) VALUES ('platform', 'Shahid', 'مصر')")

    command.upgrade(cfg, "head")

    with psycopg.connect(empty_database) as conn:
        missing = conn.execute("SELECT count(*) FROM channels WHERE sync_xid IS NULL").fetchone()[0]
        total = conn.execute("SELECT count(*) FROM channels").fetchone()[0]
    assert total == 2
    assert missing == 0


def test_the_backfill_leaves_updated_at_and_the_trigger_on(empty_database):
    """The backfill isn't an edit: no channel's `updated_at` moves, and `set_updated_at` works after it."""
    cfg = _alembic(empty_database)
    command.upgrade(cfg, "0009")
    with psycopg.connect(empty_database, autocommit=True) as conn:
        channel_id = _seed_satellite_channel(conn)
        conn.execute("UPDATE channels SET updated_at = '2026-10-01T00:00:00Z' WHERE id = %s", (channel_id,))
        before = conn.execute("SELECT updated_at FROM channels WHERE id = %s", (channel_id,)).fetchone()[0]

    command.upgrade(cfg, "head")

    with psycopg.connect(empty_database, autocommit=True) as conn:
        after = conn.execute("SELECT updated_at FROM channels WHERE id = %s", (channel_id,)).fetchone()[0]
        enabled = conn.execute(
            "SELECT tgenabled FROM pg_trigger "
            "WHERE tgrelid = 'channels'::regclass AND tgname = 'channels_set_updated_at'"
        ).fetchone()[0]
        conn.execute("UPDATE channels SET provider = 'edited' WHERE id = %s", (channel_id,))
        edited = conn.execute("SELECT updated_at FROM channels WHERE id = %s", (channel_id,)).fetchone()[0]
    assert after == before
    assert enabled == "O"
    assert edited > before


def test_the_d6_releases_statements_still_run_after_upgrade(empty_database):
    """Expand-only: what the release before 0010 writes and reads, knowing none of its columns, still works."""
    command.upgrade(_alembic(empty_database), "head")

    with psycopg.connect(empty_database, autocommit=True) as conn:
        channel_id = _seed_satellite_channel(conn)
        conn.execute("INSERT INTO channels (kind, name, country, access) VALUES ('platform', 'Shahid', 'مصر', 'free')")
        conn.execute("UPDATE channels SET frequency_mhz = 11900, sort_order = 3 WHERE id = %s", (channel_id,))
        conn.execute("UPDATE satellites SET name_ar = 'نايل سات 201', priority = 1")
        conn.execute("UPDATE sources SET is_enabled = false WHERE name = 'legacy'")
        conn.execute(
            "INSERT INTO team_aliases (source, alias_norm, team_id) SELECT 'manual', 'x', id FROM teams LIMIT 0"
        )
        channels = conn.execute(
            "SELECT id, kind, name, satellite_id, frequency_mhz, deleted_at, updated_at FROM channels ORDER BY id"
        ).fetchall()
        satellites = conn.execute("SELECT id, slug, name_ar, name_en FROM satellites").fetchall()
        sources = conn.execute("SELECT name, kind, is_enabled, breaker_opened_at FROM sources").fetchall()

    assert [row[1] for row in channels] == ["satellite", "platform"]
    assert channels[0][4] == 11900
    assert satellites[0][2] == "نايل سات 201"
    assert ("legacy", "internal", False, None) in sources


def test_satellite_name_norm_follows_both_names(empty_database):
    command.upgrade(_alembic(empty_database), "head")

    with psycopg.connect(empty_database, autocommit=True) as conn:
        _seed_satellite_channel(conn)
        norm = conn.execute("SELECT name_norm FROM satellites").fetchone()[0]
        conn.execute("UPDATE satellites SET name_ar = 'نايلسات'")
        renamed = conn.execute("SELECT name_norm FROM satellites").fetchone()[0]
        expected = conn.execute("SELECT ar_normalize('نايل سات' || ' ' || 'Nilesat')").fetchone()[0]

    assert norm == expected
    assert renamed == "نايلسات nilesat"


def test_insert_sets_sync_xid_to_the_writing_transaction(empty_database):
    command.upgrade(_alembic(empty_database), "head")

    with psycopg.connect(empty_database) as conn:
        channel_id = _seed_satellite_channel(conn)
        own = int(conn.execute("SELECT pg_current_xact_id()::text::bigint").fetchone()[0])
        assert _sync_xid(conn, channel_id) == own
        conn.commit()


@pytest.mark.parametrize("column", sorted(SERVED_COLUMNS))
def test_an_update_to_a_served_column_moves_sync_xid(empty_database, column):
    command.upgrade(_alembic(empty_database), "head")
    with psycopg.connect(empty_database, autocommit=True) as conn:
        channel_id = _seed_satellite_channel(conn)
        before = _sync_xid(conn, channel_id)
        # The column and value come from the constant table above, never from input.
        sql = f"UPDATE channels SET {column} = {SERVED_COLUMNS[column]} WHERE id = %s"  # noqa: S608
        conn.execute(sql, (channel_id,))
        after = _sync_xid(conn, channel_id)
    assert after > before


def test_kind_satellite_id_logo_and_placeholder_changes_move_sync_xid(empty_database):
    command.upgrade(_alembic(empty_database), "head")
    with psycopg.connect(empty_database, autocommit=True) as conn:
        channel_id = _seed_satellite_channel(conn)
        seen = [_sync_xid(conn, channel_id)]

        conn.execute(
            "INSERT INTO media_assets (sha256, kind, path, mime, bytes, width, height) "
            "VALUES (repeat('a', 64), 'logo', 'c/a.webp', 'image/webp', 10, 64, 64)"
        )
        conn.execute("UPDATE channels SET logo_asset_id = (SELECT id FROM media_assets) WHERE id = %s", (channel_id,))
        seen.append(_sync_xid(conn, channel_id))

        conn.execute("UPDATE channels SET placeholder_source = 'livesoccertv' WHERE id = %s", (channel_id,))
        seen.append(_sync_xid(conn, channel_id))

        conn.execute(
            "INSERT INTO satellites (slug, name_en, name_ar, orbital_position) VALUES ('badr', 'Badr', 'عرب سات', 26.0)"
        )
        conn.execute(
            "UPDATE channels SET satellite_id = (SELECT id FROM satellites WHERE slug = 'badr') WHERE id = %s",
            (channel_id,),
        )
        seen.append(_sync_xid(conn, channel_id))

        conn.execute(
            "UPDATE channels SET kind = 'platform', satellite_id = NULL, frequency_mhz = NULL, polarization = NULL, "
            "symbol_rate = NULL, beam = NULL, frequency_note = NULL WHERE id = %s",
            (channel_id,),
        )
        seen.append(_sync_xid(conn, channel_id))

    assert seen == sorted(set(seen))


@pytest.mark.parametrize("column", sorted(UNSERVED_COLUMNS))
def test_an_update_to_an_unserved_column_leaves_sync_xid(empty_database, column):
    command.upgrade(_alembic(empty_database), "head")
    with psycopg.connect(empty_database, autocommit=True) as conn:
        channel_id = _seed_satellite_channel(conn)
        before = _sync_xid(conn, channel_id)
        sql = f"UPDATE channels SET {column} = {UNSERVED_COLUMNS[column]} WHERE id = %s"  # noqa: S608
        conn.execute(sql, (channel_id,))
        after = _sync_xid(conn, channel_id)
        same_value = _sync_xid(conn, channel_id)
        conn.execute("UPDATE channels SET name = name WHERE id = %s", (channel_id,))
        rewritten = _sync_xid(conn, channel_id)
    assert after == before
    assert rewritten == same_value


def test_merged_entities_refuses_an_unknown_entity_and_a_second_row(empty_database):
    command.upgrade(_alembic(empty_database), "head")
    with psycopg.connect(empty_database, autocommit=True) as conn:
        conn.execute("INSERT INTO merged_entities (entity, old_id, survivor_id) VALUES ('team', 5, 1)")
        with pytest.raises(psycopg.errors.UniqueViolation):
            conn.execute("INSERT INTO merged_entities (entity, old_id, survivor_id) VALUES ('team', 5, 2)")
        with pytest.raises(psycopg.errors.CheckViolation):
            conn.execute("INSERT INTO merged_entities (entity, old_id, survivor_id) VALUES ('match', 6, 1)")
        # No foreign key on the survivor: it may itself be merged (and so deleted) later.
        conn.execute("INSERT INTO merged_entities (entity, old_id, survivor_id) VALUES ('channel', 5, 999999)")
        stamped = conn.execute("SELECT count(*) FROM merged_entities WHERE merged_at IS NOT NULL").fetchone()[0]
    assert stamped == 2


def test_downgrade_drops_only_what_0010_added(empty_database):
    cfg = _alembic(empty_database)
    command.upgrade(cfg, "head")
    with psycopg.connect(empty_database, autocommit=True) as conn:
        _seed_satellite_channel(conn)

    command.downgrade(cfg, "0009")

    with psycopg.connect(empty_database, autocommit=True) as conn:
        tables = _tables(conn)
        indexes = _indexes(conn)
        triggers = {
            row[0]
            for row in conn.execute(
                "SELECT tgname FROM pg_trigger WHERE tgrelid = 'channels'::regclass AND NOT tgisinternal"
            )
        }
        gone = [
            _column(conn, "channels", "sync_xid"),
            _column(conn, "satellites", "name_norm"),
            _column(conn, "sources", "retired_at"),
        ]
        channels = conn.execute("SELECT count(*) FROM channels").fetchone()[0]
        # The D6 release's writes still work on the downgraded schema.
        conn.execute("UPDATE channels SET name = 'after downgrade'")
        version = conn.execute("SELECT version_num FROM alembic_version").fetchone()[0]

    assert gone == [None, None, None]
    assert not {"merged_entities", "bridge_diff_reports"} & tables
    assert "channels_sync_idx" not in indexes
    assert not any("alias_norm gin_trgm_ops" in d for d in indexes.values())
    assert "channels_set_sync_xid" not in triggers
    assert "channels_set_updated_at" in triggers
    assert "teams_name_norm_trgm_idx" in indexes
    assert channels == 1
    assert version == "0009"


SNAPSHOT_DIR = Path(__file__).resolve().parents[1] / "fixtures" / "snapshot"

COUNTED_TABLES = {
    "channels": "SELECT count(*) FROM channels",
    "satellites": "SELECT count(*) FROM satellites",
    "teams": "SELECT count(*) FROM teams",
    "matches": "SELECT count(*) FROM matches",
    "match_channels": "SELECT count(*) FROM match_channels",
}


def _counts(conn: psycopg.Connection) -> dict[str, int]:
    return {name: conn.execute(sql).fetchone()[0] for name, sql in COUNTED_TABLES.items()}


def test_the_snapshot_fixture_survives_up_and_down(empty_database):
    """0010 neither refuses a snapshot row nor loses one, down to 0009 and back.

    Loaded at head, since the loader uses the models; the backfill is tested above.
    """
    from sqlalchemy import create_engine
    from sqlalchemy.orm import Session

    from app.etl.report import Report
    from app.etl.snapshot import load
    from app.etl.types import read_snapshot

    cfg = _alembic(empty_database)
    command.upgrade(cfg, "head")
    engine = create_engine(empty_database.replace("postgresql://", "postgresql+psycopg://"))
    try:
        with Session(engine) as session:
            load(session, read_snapshot(str(SNAPSHOT_DIR)), Report("load-snapshot", str(SNAPSHOT_DIR)))
            session.commit()
    finally:
        engine.dispose()

    with psycopg.connect(empty_database) as conn:
        before = _counts(conn)

    with psycopg.connect(empty_database) as conn:
        backfilled = conn.execute("SELECT count(*) FROM channels WHERE sync_xid IS NOT NULL").fetchone()[0]
        named = conn.execute("SELECT count(*) FROM satellites WHERE name_norm <> ''").fetchone()[0]
    command.downgrade(cfg, "0009")
    command.upgrade(cfg, "head")

    with psycopg.connect(empty_database) as conn:
        after = _counts(conn)
        refilled = conn.execute("SELECT count(*) FROM channels WHERE sync_xid IS NOT NULL").fetchone()[0]
        version = conn.execute("SELECT version_num FROM alembic_version").fetchone()[0]

    assert after == before
    assert backfilled == before["channels"]
    assert named == before["satellites"]
    assert refilled == before["channels"]
    assert version == "0010"


def test_the_session_database_is_at_head(sync_session):
    assert sync_session.scalar(text("SELECT version_num FROM alembic_version")) == "0010"
