# Database migrations

The schema is managed by Alembic, inside the backend image. Revision `0001` is the old app's `schema.sql` unchanged, `0002` adds the MVP tables, `0003` adds `audit_log.source` and `match_channels.imported_by` ([below](#revision-0003)), `0004` adds the `broadcast_presets` and `sources` dataset names ([below](#revision-0004)), `0005` adds devices' satellites, the outbox cursor, source health, the run log and placeholder markers ([below](#revision-0005)), `0006` adds the outbox attempt counter ([below](#revision-0006)), and every later change follows expand/contract, so the old and new releases both run against the same schema (constitution, "Migrations"). Every deploy runs `alembic upgrade head` before it starts the new release. This runbook covers what happens then, how to read the state, and what to do when a migration fails. It touches production's database. Background: `backend/alembic/`, research R13.

## How a migration runs in a deploy

- `deploy.sh` step 4 runs the `migrate` service of `infra/compose/vps1.yml` (profile `tools`): the **new** image, running `alembic upgrade head`. It connects with `DATABASE_URL_SYNC` from `/srv/madar/.env`.
- `backend/alembic/env.py` runs every pending revision inside **one** transaction. On PostgreSQL, a failure therefore rolls back all the revisions of that run. A statement that can't run in a transaction, such as `CREATE INDEX CONCURRENTLY`, would break that; none exists today.
- The previous release keeps serving while the migration runs, and keeps running on the new schema if a later step fails. That is why every migration must be backward compatible.
- If the migration fails, the deploy stops with `error: migration failed; the running containers were not touched (still <tag>)`.
- **Migrations are never reversed in production.** `0001` has no downgrade, and a rollback is an older release on the newer schema ([deploy-and-rollback.md "Roll back"](deploy-and-rollback.md#roll-back)).

## Read the state

In the "Working on VPS-1" shell ([deploy-and-rollback.md](deploy-and-rollback.md#working-on-vps-1)):

```bash
dc run --rm migrate alembic current      # the revision the database is at
dc run --rm migrate alembic heads        # the newest revision this image knows
dc run --rm migrate alembic history      # every revision this image knows
```

They use the image of `IMAGE_TAG`, so they show what that release knows. An older image doesn't know newer revisions: `alembic current` then fails with `Can't locate revision …`, which is expected.

A `psql` shell on the database. The container trusts local connections, so it needs no password:

```bash
dc exec postgres psql -U madar -d madar
```

```sql
SELECT version_num FROM alembic_version;
```

## Run it by hand

Normally the deploy does this. To run it outside a deploy, with a tag's image:

```bash
IMAGE_TAG=<tag> dc run --rm -T migrate
```

## When a migration fails

1. Read the error in the deploy job's log, just above the `migration failed` line, or run it by hand as above.
2. Nothing needs undoing in the database: the transaction rolled back, and `alembic current` still shows the old revision. The previous release is still serving.
3. Reproduce it locally against the `dev.yml` PostgreSQL ([local-dev.md](local-dev.md)): `cd backend && uv run alembic upgrade head`.
4. Fix it in a new commit and merge. The next deploy runs it again.

If a migration did leave partial changes (a non-transactional statement), check what it did in `psql` (`\d <table>`) before you fix it forward. Don't edit `alembic_version` by hand unless the fix needs it, and note what you did in the PR.

## Revision 0003

Added on D2 (`backend/alembic/versions/0003_audit_source_link_origin.py`). Two additive changes, so the release before it keeps running on the new schema:

- `audit_log.source` (nullable, references `sources(name)`) names the importer behind a change. `ck_audit_log_actor` requires a row to have an admin **or** a source, never both (neither is a CLI action).
- `match_channels.imported_by` (nullable, references `sources(name)`) records which importer first brought a channel link. `NULL` means an editor added it. The migration backfills it with `UPDATE match_channels SET imported_by = source WHERE source <> 'manual'`, in the same transaction as the two `ALTER TABLE`s.

Check it after a deploy, in `psql` ([above](#read-the-state)):

```sql
SELECT version_num FROM alembic_version;                       -- 0003
SELECT count(*) FILTER (WHERE source <> 'manual' AND imported_by IS NULL) AS missed   -- must be 0
FROM match_channels;
```

`/v1` doesn't read either column. The migration has a downgrade (it drops both columns and the CHECK), meant for a local database: `cd backend && uv run alembic downgrade 0002 && uv run alembic upgrade head`. In production a rollback is the older release on the newer schema, as for every revision ([deploy-and-rollback.md "Roll back"](deploy-and-rollback.md#roll-back)).

## Revision 0004

Added on D2 (`backend/alembic/versions/0004_list_datasets.py`). It widens `ck_dataset_versions_name`
by two names, `broadcast_presets` and `sources`, and inserts both rows at version 0, so the two
read-only admin lists can answer `304` (constitution VI). No table or column changes, so the release
before it keeps running on the new schema. The downgrade deletes the two rows and restores the
eight-name CHECK.

```sql
SELECT name, version FROM dataset_versions ORDER BY name;       -- ten rows, both new ones at 0
```

## Revision 0009 (D6)

`0009_notifications_and_accounts` adds `channel_frequency_changes` and `match_channel_changes`, the
outbox's `error` and `audit_log_id`, `match_live_state.push_memory`, `admin_users.must_change_password`
and `admin_users.test_device_id`, the `broadcasts` lockable value and the `stopped` run status, and the
`outbox` and `admin_users` dataset names. It is expand-only.

Its downgrade rewrites, in this order, the two values the release before it cannot read:

```sql
UPDATE import_runs SET status = 'failed' WHERE status = 'stopped';
UPDATE matches SET locked_fields = array_remove(locked_fields, 'broadcasts')
 WHERE 'broadcasts' = ANY (locked_fields);
```

then restores both CHECKs, deletes the two dataset rows, drops the new columns and the two tables. A
`stopped` run therefore reads `failed` after a rollback, and an editor's broadcaster slots are no longer
protected from importers (the slots themselves stay). Nothing is lost from the history a follower was
told: `channel_frequency_changes` goes with the rollback, and the runbook for a re-deploy does not
recreate it, so re-check the channel page after a rollback ([deploy-and-rollback.md](deploy-and-rollback.md)).

## Revision 0010 (D7)

`0010_sync_search_merge` (`backend/alembic/versions/0010_sync_search_merge.py`). Expand-only: one new
column with a default, one generated column, indexes, two tables and one nullable column, so the D6 release
keeps running on the new schema during a deploy and after a rollback.

- `channels.sync_xid xid8 NOT NULL DEFAULT pg_current_xact_id()`, with the index
  `channels_sync_idx (sync_xid, id)`. The backfill is one `UPDATE` (about 2,400 rows) with the
  `channels_set_updated_at` trigger off for that statement, so no row's `updated_at` changes. The trigger
  `channels_set_sync_xid` (BEFORE INSERT OR UPDATE) then sets it to the writing transaction's id on an
  insert, and on an update only when a column `/v1/channels/sync` serves changes (`name`, `display_name`,
  `logo_asset_id`, `category`, `kind`, `satellite_id`, the tuning, `frequency_note`, `access`, `provider`,
  `package`, `beam`, `country`, `frequency_changed_at`, `deleted_at`, `placeholder_source`). A `sort_order`,
  `show_in_match` or `locked_fields` change leaves it, so the sync doesn't resend the row.
- `satellites.name_norm`: generated, `ar_normalize` of `name_ar` and `name_en`, for `/v1/search`.
- GIN trigram indexes on `team_aliases`, `competition_aliases` and `channel_aliases` (`alias_norm`).
- `merged_entities (entity, old_id, survivor_id, merged_by, merged_at)`, primary key `(entity, old_id)`:
  which team or channel a merged duplicate became ([content-merges.md](content-merges.md)). No foreign key
  on `survivor_id`, because a survivor can be merged later.
- `sources.retired_at timestamptz`: set by `retire-source` ([imports-and-sources.md](imports-and-sources.md#retire-or-unretire-a-source)).
- `bridge_diff_reports (day, clean, counts, gaps, explained, created_at)`: the bridge's daily shadow-run
  report, written by Lane B2's `ops.bridge_diff`.

Check it after a deploy:

```sql
SELECT version_num FROM alembic_version;                                         -- 0010
SELECT count(*) FROM channels WHERE sync_xid IS NULL;                            -- 0
SELECT tgname FROM pg_trigger WHERE tgname = 'channels_set_sync_xid';            -- 1 row
SELECT to_regclass('merged_entities'), to_regclass('bridge_diff_reports');       -- both set
SELECT count(*) FROM information_schema.columns
 WHERE (table_name, column_name) IN (('satellites', 'name_norm'), ('sources', 'retired_at'));  -- 2
```

While it runs, the migration's one transaction holds `channels` locked (the new column and its backfill):
the D6 release's channel reads wait the few seconds it takes, and none fails. No admin entity version
changes: `sync_xid` and the generated `name_norm` are left out of the hash (`services/admin/versions.py`),
so an editor's open A8 isn't made stale by the deploy.

**Rolling back the D7 release** runs the D6 image on this schema, as for every revision
([above](#how-a-migration-runs-in-a-deploy)); it never runs the downgrade. What still works, until the
re-deploy:

- Every D6 read and write. The trigger is in the database, so it keeps stamping the D6 release's channel
  writes: the apps keep their channel table and their cursor, and their next sync after the re-deploy
  sends only what changed meanwhile.
- The merges already done stay done: the duplicates' references are on the survivors, and the merge
  records and audit rows are kept.

What answers an error or stops (checked against the D6 release's two apps):

- `GET /v1/channels/sync` answers `422 validation_error`: the D6 release reads `sync` as a channel id
  (`/v1/channels/{channel_id}`). `GET /v1/search` answers `404 not_found`.
- The admin's merge tool (A5, A8): both previews (`POST /admin/api/teams/merge/preview`, `…/channels/merge/preview`)
  answer `404 not_found`, and both commits (`POST /admin/api/teams/merge`, `…/channels/merge`) answer
  `405 method_not_allowed`, because the path matches `/{team_id}` or `/{channel_id}`, which take no `POST`.
- Preset writes (A11): `POST /admin/api/broadcast-presets` answers `405 method_not_allowed` (the D6 release has
  only its `GET`), and `PATCH` and `DELETE /admin/api/broadcast-presets/{id}` answer `404 not_found`.
- A merged team's or channel's old id answers `404` (`team_not_found`, `channel_not_found`): the D6 release
  doesn't read `merged_entities`.
- `retired_at` is ignored, so a retired source runs again on its next beat slot. Pause it in A13 before
  rolling VPS-2 back.
- No `bridge_diff_reports` row is written for those days.

The downgrade is for a local database, as for every revision: `cd backend && uv run alembic downgrade 0009`.
It drops exactly these: the two tables (with the merge records and the diff history in them),
`sources.retired_at`, the alias indexes, `satellites.name_norm`, the trigger and its function, the index
and `channels.sync_xid`. A later `upgrade` backfills every row again with a newer transaction id, so a
cursor from before the downgrade resends every carriage once, and every soft-deleted row as a deleted id.

## Writing a migration

The rules (constitution, "Migrations"):

- **Expand:** add tables, and nullable or defaulted columns. Backfill in the same or a later revision.
- **Switch:** release code that uses the new shape, while still accepting the old one.
- **Contract:** drop the old columns in a **later** release, once no running or rollback-target release reads them.
- Never rename or drop something the previous release reads, in the same release that stops reading it.
- `0001` is `schema.sql` unchanged, and a test checks its SQL file hash. Never edit it.

Rolling back by redeploying an older release through `deploy.sh` runs that release's `alembic upgrade head`. That fails once the database is at a revision the older image doesn't know. Use the manual rollback instead ([deploy-and-rollback.md "Roll back"](deploy-and-rollback.md#roll-back)).

## Revision 0005

Added on D3 (`backend/alembic/versions/0005_devices_outbox_sources.py`). Expand-only: every change is a nullable column or one with a default, so the D2 release keeps running on the new schema.

- `devices.satellite_ids bigint[] NOT NULL DEFAULT '{}'`, `ck_devices_satellite_ids` (`cardinality <= 32`): the device's dish, which words its reminders. Not a foreign key (arrays can't be); the API checks ids on write and the dispatcher ignores ids that no longer exist.
- `notification_outbox.claimed_at timestamptz`, `cursor_device_id bigint NOT NULL DEFAULT 0`, index `notification_outbox_sending_idx` on `claimed_at WHERE status = 'sending'`: reclaim a row a dead worker left in `sending`, resume a partly sent one without sending twice.
- `sources.consecutive_failures integer NOT NULL DEFAULT 0` (`>= 0`), `breaker_opened_at`, `last_success_at`, `last_zero_alert_on date`: the circuit breaker and the zero-items alarm. Lane B2 writes them only through `app/adapters/health.py`.
- `import_runs.log jsonb`: the compact run log (≤ 64 KB, truncated lists), read by `api-admin` on VPS-1, which cannot see VPS-2's `run.json`.
- `channels.placeholder_source text REFERENCES sources(name)`, index `channels_placeholder_idx` on `placeholder_source WHERE placeholder_source IS NOT NULL`: an importer-created placeholder, hidden from every public read until an editor saves it with `show_in_match: true`.

Check it after a deploy:

```sql
SELECT column_name FROM information_schema.columns
 WHERE table_name IN ('devices', 'notification_outbox', 'sources', 'import_runs', 'channels')
   AND column_name IN ('satellite_ids', 'claimed_at', 'cursor_device_id', 'consecutive_failures',
                       'breaker_opened_at', 'last_success_at', 'last_zero_alert_on', 'log', 'placeholder_source');
```

Nine rows. The downgrade drops them all and leaves every other row unchanged; no data migration is needed.

## Revision 0006

Added on D3, round 1 (`backend/alembic/versions/0006_outbox_attempts.py`). Expand-only: one column with a default, so the release before it keeps running on the new schema.

- `notification_outbox.attempts integer NOT NULL DEFAULT 0`, `ck_notification_outbox_attempts` (`>= 0`): how many whole-call failures a reminder has had. At 5 the dispatcher marks the row `failed` and stops claiming it, so a broken FCM credential cannot leave a row `pending` for ever (the every-minute beat used to re-claim it as a new task, so the Celery retry count never ran out).

Check it after a deploy:

```sql
SELECT column_name FROM information_schema.columns
 WHERE table_name = 'notification_outbox' AND column_name = 'attempts';
```

One row. The downgrade drops it and leaves every other row unchanged; no data migration is needed.

## Revision 0008

Added by spec 031 (`backend/alembic/versions/0008_live_sources.py`). Expand-only: nullable columns, one new table and one new source, so the release before it keeps running on the new schema. `match_live_state.candidate` is no longer written, and stays for rollback.

- `match_live_state`: `score_first_source`, `score_changed_at`, `drop_since`, `status_drop_since`, `fulltime_source`, `fulltime_since`, `finish_wait_since`: what the [live rules](live-poller.md#the-rules-in-short) remember.
- `match_source_readings`: `peak_minute smallint`, `peak_period text`: the highest minute each source has shown.
- `match_events.missing_since`: an event's deletion waits for five minutes of absence.
- `match_stats (match_id, source, stats jsonb, updated_at)`, primary key `(match_id, source)`, `ON DELETE CASCADE`: Goal.com's summary, never served to clients.
- `sources`: the row `('goal', 'internal')`. `GET /sources` hides it by name.

Check it after a deploy:

```sql
SELECT version_num FROM alembic_version;                                 -- 0008
SELECT count(*) FROM information_schema.columns
 WHERE (table_name, column_name) IN (('match_live_state', 'drop_since'),
                                     ('match_source_readings', 'peak_minute'),
                                     ('match_events', 'missing_since'),
                                     ('match_stats', 'stats'));          -- 4
SELECT name, kind FROM sources WHERE name = 'goal';                      -- goal, internal
```

The downgrade drops all of it and removes `goal`'s rows from the tables the poller or an editor's name mapping can fill, then the source itself. Other sources' rows stay.
