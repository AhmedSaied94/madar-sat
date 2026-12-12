# Data model: D7 · Sync, search and sources

One expand-only revision, `0010_sync_search_merge.py` (Lane B1). Nothing is renamed or dropped, so the D6 release runs against it during a deploy and after a rollback. The downgrade drops only what `0010` adds, and is tested.

## PostgreSQL changes (`0010`)

| Change | Detail | Why |
|---|---|---|
| `channels.sync_xid xid8 NOT NULL DEFAULT pg_current_xact_id()` | Backfilled in the revision by `UPDATE channels SET sync_xid = pg_current_xact_id()`, one statement, about 2,400 rows | Sync cursor ([R1](research.md#r1-the-sync-cursor)) |
| Trigger `channels_set_sync_xid` | BEFORE INSERT OR UPDATE. On update it sets `sync_xid` only when a served column changes: `name, display_name, logo_asset_id, category, kind, satellite_id, frequency_mhz, polarization, symbol_rate, frequency_note, access, provider, package, beam, country, frequency_changed_at, deleted_at, placeholder_source` | Unchanged rows aren't re-sent |
| Index `channels_sync_idx (sync_xid, id)` | btree | Keyset pages |
| `satellites.name_norm text GENERATED ALWAYS AS (ar_normalize(coalesce(name_ar,'') || ' ' || coalesce(name_en,''))) STORED` | No index needed (32 rows) | Search ([R3](research.md#r3-search)) |
| GIN `gin_trgm_ops` on `team_aliases.alias_norm`, `competition_aliases.alias_norm`, `channel_aliases.alias_norm` | | Alias search |
| `merged_entities (entity text CHECK IN ('team','channel'), old_id bigint, survivor_id bigint NOT NULL, merged_by bigint REFERENCES admin_users ON DELETE SET NULL, merged_at timestamptz NOT NULL DEFAULT now(), PRIMARY KEY (entity, old_id))` | No FK on `survivor_id` (a survivor can itself be merged later; lookups follow the chain) | Merged IDs on public reads ([R6](research.md#r6-merges)) |
| `sources.retired_at timestamptz` | NULL = active | Retiring the bridge ([R8](research.md#r8-the-bridges-shadow-run)) |
| `bridge_diff_reports (day date PRIMARY KEY, clean boolean NOT NULL, counts jsonb NOT NULL, gaps jsonb NOT NULL, explained jsonb NOT NULL, created_at timestamptz NOT NULL DEFAULT now())` | `gaps` is capped to 200 entries per kind; the counts stay exact | Shadow run evidence |

No new `dataset_versions` name: sync reads `channels`, search reads existing ones, and `bridge_diff_reports` isn't public.

## Merge: what moves

The order inside the one transaction, after the rows are locked ([R6](research.md#r6-merges)).

### Team (duplicates `D`, survivor `S`)

| Table | Action |
|---|---|
| `matches.home_team_id`, `away_team_id` | `D → S`. Refused beforehand if a match has `S` and `D`, or two duplicates, on opposite sides |
| `team_external_ids` | Move. A `(source)` the survivor already has: drop the duplicate's, and list it in the preview |
| `team_competitions` | Union into `S` (`ON CONFLICT DO NOTHING`) |
| `livesoccertv_teams.team_id` | `D → S` |
| `team_aliases` | Repoint `D → S` (`ON CONFLICT DO NOTHING`), then add `('manual', D.name_norm, '', S)`. Every importer's resolver, and the live poller through `resolve_team`, reads its own source's aliases first and then `manual` ones, so `D`'s old spelling resolves to `S` (`backend/app/adapters/resolve.py`) |
| `device_follows.team_id` | Insert `S` per follower `ON CONFLICT DO NOTHING`, then delete `D`'s |
| `unresolved_names.target_id` (team kind) | `D → S` |
| `notification_outbox.audience` (status `pending`, `team_id = D`) | Rewrite to `S` |
| `merged_entities` | `('team', D, S)` |
| `teams` | Delete `D` |

### Channel (same `kind` and `satellite_id`)

| Table | Action |
|---|---|
| `match_channels` | `D → S`. Where `(match, S)` already exists: keep `S`'s row, fill its null `commentator_id` / `commentator2_id` from `D`'s, keep `is_hidden = S.is_hidden OR D.is_hidden`, then delete `D`'s |
| `match_channel_changes` | Repoint. Rows colliding on `(match_id, channel_id, action)` are dropped |
| `channel_frequency_changes` | Repoint (history joins the survivor's) |
| `channel_aliases` | Repoint, then add `('manual', D.name_norm, S)`, which every importer resolves after its own source's aliases, as for teams |
| `device_follows.channel_id` | As for teams |
| `unresolved_names.target_id` (channel kind) | `D → S` |
| `notification_outbox.audience` (pending, `channel_id = D`) | Rewrite |
| `merged_entities` | `('channel', D, S)` |
| `channels` | Soft-delete `D` (`deleted_at = now()`), which the sync reports as deleted |

The survivor's own fields are not changed: its frequency, logo and names win. The editor fixes them in A8 afterwards if needed.

## Drift (app), `schemaVersion` 4

| Change | Detail |
|---|---|
| `Carriages` table | `id int PK`, `satelliteId int` (indexed), `name`, `displayName?`, `nameNorm` (computed by the app with `normalizeSearch` at write), `logo?`, `category?`, `frequencyMhz?`, `polarization?`, `symbolRate?`, `frequencyNote?`, `access`, `provider?`, `package?`, `beam?`, `country?`, `frequencyChangedAt?`, `syncedAt` |
| `app_settings` keys | `channels.sync_cursor`, `channels.synced_at`, `search.recent` (JSON array, ≤ 10). New keys need no migration |
| Migration | `from < 4: createTable(carriages)`, with a migration test like `migration_v3_test.dart` |
| Match windows | Non-football windows are keyed `<day>|sport=<s>` (plus the existing `|satIds` suffix). Football keys are unchanged |

## Entities from the spec

| Spec entity | Where it lives |
|---|---|
| Sync cursor | Opaque string; drift `channels.sync_cursor` |
| Deleted carriage record | Soft-deleted / placeholder / non-satellite `channels` rows, seen through `sync_xid` |
| Search result | Computed per request, never stored on the server |
| Merge | `merged_entities` + one `audit_log` row (`action = 'merge'`) |
| Broadcaster preset / hidden channel name | `broadcast_presets`, `hidden_channel_names` (existing) |
| Diff report day | `bridge_diff_reports` |
| Alert route | Code (`app/adapters/alerts.py` severity) + Redis `alerts:digest:<day>`; Kuma's two notifications |
