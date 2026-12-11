"""0010: the channel sync cursor, search, merges, retired sources and the bridge diff (D7, Lane B1).

Revision ID: 0010
Revises: 0009
Create Date: 2026-11-19

Expand-only: one new column with a default, one generated column, new indexes and tables, and one
nullable column, so the release before this revision keeps running against it (constitution,
Migrations). The downgrade drops exactly these.

- ``channels.sync_xid``: the writing transaction's id, set by ``channels_set_sync_xid`` on insert and
  on an update that changes a column ``/v1/channels/sync`` serves. The sync's keyset (research R1);
- ``satellites.name_norm``: both names, normalized, for ``/v1/search`` (R3);
- trigram indexes on the three alias tables (R3);
- ``merged_entities``: which team or channel a merged duplicate became (R6). No foreign key on
  ``survivor_id``: a survivor may itself be merged later, and readers follow the chain;
- ``sources.retired_at``: a retired source no longer runs (R8);
- ``bridge_diff_reports``: one row per Cairo day of the bridge's shadow run, written by Lane B2 (R8).
"""

from __future__ import annotations

from alembic import op

revision = "0010"
down_revision = "0009"
branch_labels = None
depends_on = None

# The columns /v1/channels/sync serves or derives a row's deletion from (data-model, research R2).
# ``name_norm`` follows ``name`` and can't be read by a BEFORE trigger, being generated.
SYNC_COLUMNS = (
    "name",
    "display_name",
    "logo_asset_id",
    "category",
    "kind",
    "satellite_id",
    "frequency_mhz",
    "polarization",
    "symbol_rate",
    "frequency_note",
    "access",
    "provider",
    "package",
    "beam",
    "country",
    "frequency_changed_at",
    "deleted_at",
    "placeholder_source",
)

ALIAS_TABLES = ("team_aliases", "competition_aliases", "channel_aliases")


def _changed() -> str:
    return " OR ".join(f"NEW.{name} IS DISTINCT FROM OLD.{name}" for name in SYNC_COLUMNS)


def upgrade() -> None:
    # One statement for the backfill (about 2,400 rows), then the trigger keeps it. The backfill
    # changes nothing anyone edited, so `channels_set_updated_at` (which would stamp every row with
    # now(), the new column being a change to it) is off for that one statement, in this transaction.
    op.execute("ALTER TABLE channels ADD COLUMN sync_xid xid8")
    op.execute("ALTER TABLE channels DISABLE TRIGGER channels_set_updated_at")
    op.execute("UPDATE channels SET sync_xid = pg_current_xact_id()")
    op.execute("ALTER TABLE channels ENABLE TRIGGER channels_set_updated_at")
    op.execute("ALTER TABLE channels ALTER COLUMN sync_xid SET DEFAULT pg_current_xact_id()")
    op.execute("ALTER TABLE channels ALTER COLUMN sync_xid SET NOT NULL")
    op.execute("CREATE INDEX channels_sync_idx ON channels (sync_xid, id)")
    op.execute(
        f"""
        CREATE FUNCTION channels_set_sync_xid() RETURNS trigger LANGUAGE plpgsql AS $$
        BEGIN
          IF TG_OP = 'INSERT' THEN
            NEW.sync_xid := pg_current_xact_id();
          ELSIF {_changed()} THEN
            NEW.sync_xid := pg_current_xact_id();
          ELSE
            NEW.sync_xid := OLD.sync_xid;
          END IF;
          RETURN NEW;
        END
        $$
        """
    )
    op.execute(
        "CREATE TRIGGER channels_set_sync_xid BEFORE INSERT OR UPDATE ON channels "
        "FOR EACH ROW EXECUTE FUNCTION channels_set_sync_xid()"
    )

    op.execute(
        "ALTER TABLE satellites ADD COLUMN name_norm text NOT NULL "
        "GENERATED ALWAYS AS (ar_normalize(coalesce(name_ar, '') || ' ' || coalesce(name_en, ''))) STORED"
    )
    for table in ALIAS_TABLES:
        op.execute(f"CREATE INDEX {table}_alias_norm_trgm_idx ON {table} USING gin (alias_norm gin_trgm_ops)")

    op.execute(
        """
        CREATE TABLE merged_entities (
          entity      text NOT NULL CONSTRAINT ck_merged_entities_entity CHECK (entity IN ('team', 'channel')),
          old_id      bigint NOT NULL,
          survivor_id bigint NOT NULL,
          merged_by   bigint REFERENCES admin_users (id) ON DELETE SET NULL,
          merged_at   timestamptz NOT NULL DEFAULT now(),
          PRIMARY KEY (entity, old_id)
        )
        """
    )
    op.execute("ALTER TABLE sources ADD COLUMN retired_at timestamptz")
    op.execute(
        """
        CREATE TABLE bridge_diff_reports (
          day        date PRIMARY KEY,
          clean      boolean NOT NULL,
          counts     jsonb NOT NULL,
          gaps       jsonb NOT NULL,
          explained  jsonb NOT NULL,
          created_at timestamptz NOT NULL DEFAULT now()
        )
        """
    )


def downgrade() -> None:
    op.execute("DROP TABLE bridge_diff_reports")
    op.execute("ALTER TABLE sources DROP COLUMN retired_at")
    op.execute("DROP TABLE merged_entities")
    for table in ALIAS_TABLES:
        op.execute(f"DROP INDEX {table}_alias_norm_trgm_idx")
    op.execute("ALTER TABLE satellites DROP COLUMN name_norm")
    op.execute("DROP TRIGGER channels_set_sync_xid ON channels")
    op.execute("DROP FUNCTION channels_set_sync_xid()")
    op.execute("DROP INDEX channels_sync_idx")
    op.execute("ALTER TABLE channels DROP COLUMN sync_xid")
