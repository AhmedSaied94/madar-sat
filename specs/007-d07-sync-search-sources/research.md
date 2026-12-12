# Research: D7 · Sync, search and sources

Decisions behind [plan.md](plan.md). Each says what was chosen, why, and what was rejected. Evidence comes from reading the code on `master` at 9977ef8 (#50) and `docs/owner-actions.md`.

## R1. The sync cursor

**Decision.** A new column `channels.sync_xid xid8`, set by a trigger to `pg_current_xact_id()` on every insert and on every update that changes a column the sync serves. The cursor is opaque base64 of `{v, floor, start, after, full}`. A **pass** is the pages from one up-to-date cursor (no `after`, or no cursor at all) to the next.

- A page reads satellite-shaped rows (FR-010; see R2) with `sync_xid >= floor`, ordered by `(sync_xid, id)` and starting after `after = (sync_xid, id)`, up to 500 rows.
- **The floor is read before a pass's first page.** That page reads `pg_snapshot_xmin(pg_current_snapshot())` before its query and keeps it as `start`. Continuation cursors carry it unchanged.
- A full page returns a continuation cursor with the same `floor` and `start`, and the last row's `(sync_xid, id)` as `after`.
- The last page returns `{floor: start, after: none}`: the next pass's floor is the `xmin` read before this pass's first page, not the last page's.
- **An up-to-date cursor that finds nothing comes back unchanged.** When the request's cursor has no `after` and the page has no upserts and no deleted IDs, `next_cursor` is the request's cursor, not a new floor. That's safe: every transaction below the floor had finished when the floor was taken, and any still running will commit rows at or above it, which the next scan finds. Without this rule the floor moves on almost every call, so each repeat is a new cache key with no stored `ETag`, and the `304` of FR-013 never happens. A continuation cursor (with `after`) that finds nothing still ends its pass with `floor: start`: rows between its floor and its `after` can commit late, and only a reset `after` reaches them.

**Why the first page's `xmin`, not the last's** (approved by the owner on 2026-12-12; B1 found it in T019). A transaction open during the first page whose rows sort behind the pass's position, and that commits before the last page, sits below the last page's `xmin`. A floor taken there would skip it for good. Taken before the first page, the floor is at or below that transaction's ID, so the next pass sends its rows. `test_the_floor_is_taken_at_a_passs_first_page_not_its_last` covers it.

**Rationale.** `updated_at` is the transaction's start time, so a long import that started before a client's read and commits after it would put rows behind the client's cursor, and they'd never be sent. Every transaction with an ID below a snapshot's `xmin` had finished when it was taken, so a floor at the `xmin` read before a pass can't skip a commit. Rows from transactions at or above `xmin` that were already visible get sent a second time on the next sync. Upserts are idempotent, so that costs bytes, not correctness. Postgres 16 has `xid8` and `pg_current_snapshot()`. Wraparound isn't a concern for 64-bit IDs.

**Changes the sync must see.** The channel row itself. Its logo asset, because `logo_asset_id` changes and the URL is content-addressed. A kind change. Soft delete and restore. Placeholder flag changes. A satellite rename doesn't touch carriages: rows carry `satellite_id`, and the app reads names from its cached `/v1/satellites` (R2). A `MEDIA_BASE_URL` or contract change bumps `v`, and an old `v` gets `sync_reset`.

**Rejected.**
- `(updated_at, id)` with a lag window: no window is safe against a long import.
- A sequence column set by trigger: it's assigned at write time, not commit time, so it has the same hole.
- A change-log table: one more write per channel change, for the same answer.

## R2. What a sync row carries, and what counts as deleted

**Decision.**
- **Upserts** are `SyncCarriage`: `id, name, display_name, logo, category, satellite_id, frequency {mhz,pol,sr}|null, frequency_note, access, provider, package, beam, country, frequency_changed_at`. That's `ChannelCarriage` with `satellite_id` in place of the nested `SatelliteRef`, and without `kind`: every synced row is a satellite carriage (clarified 2026-11-10).
- **Deletes:** a row seen by the scan that is soft-deleted, a placeholder, or no longer `kind = 'satellite'` goes into `deleted_ids`. So does a merged duplicate, which is soft-deleted (R6).
- **First sync** (no cursor) sends only live satellite rows and no `deleted_ids`.
- **Terrestrial rows** (`kind = 'terrestrial'`) need a `satellite_id` but aren't dish carriages. They're excluded like platforms, because S5.2 lists only satellite rows today. The plan checks this against `satellites.py` during B1's first task.

**Rationale.** About 949 rows at roughly 350 bytes gives about 330 KB raw and about 45 KB gzipped for the first sync. One changed carriage gives about 400 bytes, well under SC-001's 5 KB. The nested satellite would repeat 32 satellites' names 949 times. Hidden channel names aren't applied, the same as `/v1/satellites/{id}/channels` today: the A11 list hides names "on any match", not from a dish's channel list.

**Rejected.** Syncing the full `ChannelCarriage`. Hard deletes with a tombstone table: channels are never hard-deleted (`match_channels` has no `ON DELETE`), so soft-deleted rows are the tombstones, kept indefinitely. FR-012's "at least 30 days" is therefore met with no extra work. `sync_reset` covers only a changed `v` or a cursor that won't decode.

## R3. Search

**Decision.**
- **Endpoint.** One `GET /v1/search?q&types&limit`. It normalizes `q` with `app/domain/arabic.ar_normalize` (the SQL function's twin) and refuses anything under 2 or over 64 characters after normalizing (`search_query_invalid`).
- **Queries.** One query per type, `UNION ALL`, each ranking by:
  1. exact match (`name_norm = q`);
  2. prefix (`name_norm LIKE q || '%'`);
  3. `word_similarity(q, name_norm)` ≥ 0.4, using the `<%` operator and the existing GIN trigram indexes.

  Alias rows (`team_aliases`, `competition_aliases`, `channel_aliases`) join through their `alias_norm`, and each entity is returned once.
- **Per type.**
  - Satellites gain a generated `name_norm` = `ar_normalize(coalesce(name_ar,'') || ' ' || coalesce(name_en,''))` in `0010`.
  - Channels are de-duplicated by `name_norm`. The representative carriage is the live satellite row with the lowest `(show_in_match desc, sort_order, id)`, otherwise the first platform row, so S6 opens a carriage and lists the others.
  - Hidden names, placeholders, soft-deleted rows and other sports' competitions are excluded.
- **Limits.** 5 per type by default. With a `types` filter, `limit` may go up to 20.
- **Caching.** Route id `search`, TTL 300 s. Datasets: teams, competitions, channels, commentators, satellites. The key uses the normalized `q`, so «الأهلي» and «الاهلي» share one entry.
- **Highlighting** is done by the client with `normalizeSearch` (the app's existing twin), so the response carries no spans (FR-024's "enough to highlight").

**Typo tolerance.** `word_similarity` at 0.4 finds «الاهلى» → «الأهلي» exactly after normalizing. On 5+ letter names it also finds one wrong letter («الزملك» → «الزمالك»). It's checked against 50 snapshot names in a test (SC-002), and the threshold is a named constant tuned by that test.

**Rejected.**
- `similarity()` (whole string): short queries against long names score too low.
- Full-text search: no stemming helps names.
- Highlight spans from the server: they double the normalization logic across languages with no gain.

## R4. Rights holders for S11

**Decision.** The list route and its filters exist (`catalog.py:135-165`). D7 adds three fields to `RightsHolder`, all additive:
- `competitions_preview` (the first 4 `NamedRef` with logo, in `sort_order`);
- `competitions_count`;
- `package_count`: the number of `rights_holder_carriages` rows, which PB S11 calls packages («باقة»).

`RightsHolderDetail.carriages[]` gains `package`. Competition logos come from the competition rows. The route keeps its datasets (`rights_holders, satellites, competitions`).

**Rejected.** A separate summary endpoint: one list call per segment is enough at 75 holders.

## R5. Which sports have matches

**Decision.** `GET /v1/matches` adds `meta.sports: [{sport, count}]`, counted over the requested window for every sport, whatever `sport` is set to. It's computed in the same cached response. The app shows the switcher only when `meta.sports` has a non-football entry with `count > 0` (FR-062). The window key in drift gains `|sport=<s>` for non-football windows, so football rows and keys stay as they are.

**Rejected.** A `/v1/sports` endpoint: one more call on S2's hot path. Putting the list in Remote Config: it would be static, while sporteventz's events come and go.

## R6. Merges

**Decision.**
- **API.** Two admin operations per entity type: `POST /admin/api/{teams|channels}/merge/preview` and `POST /admin/api/{teams|channels}/merge`.
- **Preview.** The body is `{survivor_id, duplicate_ids[1..10]}`. It returns:
  - what moves: matches with before/after sides, follows, aliases to add, external IDs, and for channels the links, frequency history and commentators per link;
  - the blocking conflicts;
  - a `merge_etag`, the hash of every entity's version (`bulk.py` stale-ID pattern).
- **Commit.** Same body plus `If-Match: <merge_etag>`. It runs in one transaction, in this order:
  1. lock every row `FOR UPDATE` and recompute the etag (409 `edit_conflict` with `meta.stale_ids`);
  2. move the references (data-model §Merge);
  3. turn each duplicate's `name_norm` into an alias of the survivor with `source='manual'`. The resolvers in `backend/app/adapters/resolve.py` read a source's own aliases first, then `manual` ones (own source wins; for teams, this competition before any competition), so every importer and the live poller find the survivor by the old spelling. Added on 2026-12-12 after review finding B1-R1-1: before it, the resolvers read only their own source's aliases and the `manual` row reached no importer;
  4. record each duplicate in `merged_entities`;
  5. teams: delete the duplicates. Channels: soft-delete them, which keeps the sync tombstone (R2) and `match_channels`' no-action FK.
  6. write one `audit_log` row (`action='merge'`) with the counts and IDs;
  7. bump datasets (teams: `teams, matches`; channels: `channels, satellites, matches`) as the last statement.
- **Refusals.**
  - Teams: a match with both a survivor and a duplicate (`merge_self_match`, listed in the preview); any ID missing or soft-deleted (`merge_entity_not_found`); survivor among the duplicates (`validation_failed`). Different sports can't happen for teams, which have no sport column.
  - Channels: different `kind`, or different `satellite_id` (`merge_not_duplicates`). A carriage on another satellite is the same channel's other carriage, not a duplicate.
- **Roles.** `require_editor` (clarified 2026-11-10).
- **No push.** The commit writes rows directly, not through the D6 link-save path that produces `channels_updated`. A test asserts zero outbox rows.

**Collisions while moving.**
- `device_follows`: insert the survivor's row `ON CONFLICT DO NOTHING`, then delete the duplicate's.
- `match_channels` PK `(match_id, channel_id)`: when both are on a match, keep the survivor's link and take the duplicate's commentators only if the survivor's are null.
- `match_channel_changes` unique: drop the duplicate's colliding rows.
- `team_external_ids` with the same source: keep the survivor's, drop the duplicate's. Listed in the preview as "dropped".
- Pending `notification_outbox` rows whose audience names a duplicate are rewritten to the survivor.
- `unresolved_names.target_id` is rewritten.

**`locked_fields`.** The merge doesn't add `home_team_id` / `away_team_id` to the moved matches' locks. Locking them would stop importers correcting the team on every merged match forever, and the survivor is what aliases now resolve to. This is a constitution VI exception ([plan Complexity Tracking](plan.md#complexity-tracking)).

**Merged IDs on public reads (FR-035).**
- `GET /v1/teams/{id}` and `/v1/channels/{id}`, on a miss, read `merged_entities` (following chains up to 5 hops) and return the survivor's body with `meta.merged_from: <id>`. A 200 is used rather than a redirect, so the ETag and the drift cache key keep working.
- `PUT /v1/devices/me/follows` maps merged IDs to survivors before storing, and returns the stored set.
- The app writes that set back to drift, so a follow made before the merge shows on the survivor.

**Rejected.**
- Hard-deleting channels: breaks the FK and the sync.
- A `merged_into_id` column on each table: teams have no soft delete, and a side table serves both.
- An undo: the spec makes the typed confirmation the guard.

## R7. Lists for A11

**Decision.** Broadcaster presets get create, rename and delete.
- Create: `POST /admin/api/broadcast-presets` `{name, logo_asset_id?}`.
- Rename or logo change: `PATCH /broadcast-presets/{id}` with `If-Match`.
- Delete: `DELETE /broadcast-presets/{id}` with `If-Match`.
- Every write goes through `writer.py`, writes audit, and bumps `broadcast_presets, matches`.
- Names use `Name120`, which already screens card-sharing labels.
- The table has `name UNIQUE`, so a clash is `already_exists`. Presets aren't referenced by FK (match broadcasts copy the label), so delete needs no in-use check. The plan checks `match_custom_broadcasts` for a preset FK during B1's first task.

Hidden channel names keep their existing endpoints. They're idempotent and use no `If-Match`, which is an existing exception from D2. A11 uses them as they are.

**Rejected.** Reordering presets: there's no `sort_order` column, and PB A11 doesn't ask for it.

## R8. The bridge's shadow run

**Facts.** The bridge has run unattended on the beat since D2 (owner-actions D4 T035: every `legacy` slot ran). T087 is only the manual walk-through. The bridge's data is distinguishable:
- its links have `match_channels.imported_by = 'legacy'`;
- a bridge-only match has `matches.source = 'legacy'` and no non-legacy `match_external_ids`.

The D1 snapshot also used `legacy`, but every snapshot row is before 2026-10-28, and the diff only looks at today onward.

**Decision.**
- **Daily task.** `ops.bridge_diff` runs at 21:30 UTC, after the last bridge slot (22:30 Cairo is 20:30 UTC in winter). It computes, for the Cairo day that's ending, over football matches not `postponed` / `cancelled`:
  - `missing_matches`: matches the bridge linked or created that no other source knows;
  - `fewer_channels`: matches where the bridge's visible link count exceeds the count of visible links from `livesoccertv` + `manual`;
  - `unresolved_teams`: `unresolved_names` rows with `source='legacy'` created that day.
- **Explained gaps** are excluded and listed: a bridge channel the pipeline has hidden; a bridge link to a channel that's a placeholder; a match the bridge has but an editor hid or moved.
- **Clean** means all three counts are 0.
- **Storage.** One row per day in `bridge_diff_reports` (`0010`). One info line goes to the digest: «تقرير الجسر: نظيف» or the counts.
- **CLI.** `python -m app.adapters.report diff --days 3` prints the last 3 rows and exits `0` only if all 3 are clean and consecutive. That's the owner's evidence.
- **Why the day's end.** The question is whether the pipeline had the channels by the match, not three days earlier. The same match also appears on earlier days of the window, so the end-of-day reading is the fair one.

**Retiring.** `sources.retired_at timestamptz` (`0010`), set by `python -m app.cli retire-source legacy`, which writes an audit row and bumps `sources`.
- A retired source is skipped by `schedule_fetch` with no `import_run`.
- `check_runnable` refuses it with `source_retired`.
- `/sources` shows `retired_at`, so A13 shows «متوقف نهائيًا» instead of a failing card.
- The beat entry stays in the code but no-ops, so `unretire-source` brings it back with no deploy.
- The owner then removes `SATAIR_FIREBASE_*` from VPS-2's `.env` ([secrets.md](../../docs/runbooks/secrets.md)).

The adapter's code stays for one phase, then goes in a cleanup PR.

**Rejected.**
- Diffing against "a fresh Firestore export" (SD §10 step 5): owner access to `satair-6983b` returns 403 (Gaps 11). The bridge's own reads are the same data.
- Deleting the beat entry: a re-run would need a deploy.

## R9. Alert routing

**Decision.** `send_alert(text, *, severity)`, with `severity` in `critical | warning | info` and no default, so every caller chooses.
- **`critical`:** posted at once.
- **`warning`:** posted at once with `disable_notification: true`.
- **`info`:** pushed to the Redis list `alerts:digest:<YYYY-MM-DD Cairo>` (TTL 72 h). `ops.alert_digest` at 05:30 UTC posts yesterday's list as one silent message, split at Telegram's 4,096 characters, then deletes it. If Redis fails, the info line is posted at once, silently: an alert is never dropped.
- **Recoveries** are `info`, as chosen (clarification 2026-11-10).
- **Delivery failures.** `send_alert` catches every exception, including `httpx.InvalidURL` from a token with a newline (the open B2 round-1 finding), and logs `alert_not_sent` with the severity but not the text's secrets. It never raises into the caller.

| Alert (today's text) | Raised by | Severity |
|---|---|---|
| live poller `both_down` | `live/cycle.py` | critical |
| `push` problem (row failed, > 20 % of a send) | `notifications/dispatcher.py` | critical |
| capture heartbeat stopped | `live/capture.py` | warning |
| `format:<src>`, `down:<src>`, `unknown_status:<src>` | `live/cycle.py` | warning |
| per-match `disagree`, `stuck`, `fulltime`, `stale` | `live/cycle.py`, `live/watchdog.py` | warning |
| `robots:<host>` | `live/robots_check.py` | warning |
| breaker opened ⛔ | `adapters/health.py` | warning (critical when every fixture source's breaker is open, new check in the same function) |
| zero items ⚠️ | `adapters/health.py` | warning |
| `capture-live` CLI messages | `live/capture.py` | warning (refusals, failed rounds); info (start, end, returns) |
| every `_CLOSED` recovery text | `live/problems.py` | info |
| bridge diff result | `ops.bridge_diff` | info |

**Uptime Kuma** sends its own alerts, configured in its UI. The owner creates a second Telegram notification with "Send Silently" on:
- the 4 HTTP monitors and the `backup-*` and `celery-*` push monitors keep the loud one (critical);
- `scrape-home` gets the silent one (warning).

Kuma can't use the digest. Its "up" messages stay silent on the second notification and loud on the first. That's recorded in [uptime-kuma.md](../../docs/runbooks/uptime-kuma.md) as a known limit.

**Rejected.** A second chat (the owner chose one). Severity inferred from the text's emoji: fragile, and new alerts would silently default.

## R10. The cache review (FR-032)

**Findings and decisions.**
1. **Fix.** `/v1/commentators/{id}` uses route id `commentator`, but `TTL_S` has `commentator_detail`, so it's never stored in Redis. Rename the route id to `commentator_detail`. The ETag changes once, which is harmless.
2. **Add datasets.**
   - `competition_detail`: add `commentators, satellites`. Its matches carry `commentator`, and its holders carry satellites.
   - `channel`: add `commentators`.
   - Both are bounded by the 60 s bucket today, so this is correctness on paper. It costs nothing.
3. **Leave as is.** `matches` and `match_detail` don't read `live`. The poller bumps only `live`, so status and score on those routes lag by their 60 s / 15 s bucket. That's within SD §11 for admin edits, and the 45 s live budget is served by `/v1/live`, which the app merges in. Recorded, not changed: adding `live` would empty the `matches` cache every 15 s during play.
4. **Merges** bump the datasets in R6, which cover every route that shows a team or channel.
5. **New routes.**
   - `channels_sync`: TTL 300 s; datasets `channels`; key = cursor.
   - `search`: R3.
6. The full table, route by route, goes in [response-cache-and-limits.md](../../docs/runbooks/response-cache-and-limits.md).

## R11. The app's channel table and S14 storage

**Decision.**
- **Table.** Drift `schemaVersion` 4 adds `Carriages`, one row per `SyncCarriage` keyed by `id`, indexed by `satellite_id`. The cursor and `synced_at` live in `app_settings` under `channels.sync_cursor` and `channels.synced_at`: one key/value pair, not structured data.
- **Sync service.** `ChannelSync` (`features/frequencies/data/`):
  - runs at launch and on resume, at most every 10 min;
  - pages until the cursor stops changing;
  - applies each page in one transaction;
  - on `sync_reset`, clears the table and starts over, all within one transaction for the swap.
- **Readers.**
  - S5.2 reads its list from `Carriages` by `satellite_id`, with category and search filtering as today.
  - S6 reads its own carriage and `other_carriages` from the network document as now. Offline, it falls back to `Carriages` for the carriage itself and same-`name_norm` rows. The app normalizes with `normalizeSearch` for that fallback.
  - S5 keeps `/v1/satellites` for the counts.
  - Every reader shows `StaleHint` past the freshness target (constitution II).
- **Recent searches** are a JSON list under `search.recent` in `app_settings`, at most 10, newest first. They never leave the device.

**Rejected.** A separate cursor table: one value. Replacing S6's network read: it needs upcoming matches and frequency history, which the sync doesn't carry.

## R12. Commentator rows in S14

**Decision.** A tap opens `CommentatorSheet`, a modal bottom sheet reading the existing `GET /v1/commentators/{id}`: photo, name, play button for the voice clip if present, and upcoming matches as `MatchRow`s. The follow shortcut uses `FollowKind.commentator`. S17 replaces the sheet on D15. A satellite's shortcut toggles it in `satellites.my` through `AppSettings.setSatellites`.
