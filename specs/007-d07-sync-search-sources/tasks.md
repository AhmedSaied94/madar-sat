---

description: "D7 · Sync, search and sources: tasks per lane"
---

# Tasks: D7 · Sync, search and sources

**Input**: Design documents from `specs/007-d07-sync-search-sources/`: [spec.md](spec.md), [plan.md](plan.md), [research.md](research.md), [data-model.md](data-model.md), [contracts/](contracts/), [quickstart.md](quickstart.md).

**Tests**: Mandatory (constitution, Quality Gates). In every lane, test tasks come first and must be seen failing before the code they cover.

**Organization**: one `## Lane` section per lane, each an independently testable user story, plus `## Before lanes start` and a final `## Done check`.

- A lane implements and ticks **only its own section** and changes only its own folders. Generated files are never edited by hand.
- **006's open tasks come first** in each lane (spec FR-001), under "Carried from 006", with their 006 ID. Owner-only items are listed so the lane knows what it waits on; they're done by the owner and ticked from `docs/owner-actions.md`.
- Review fix tasks are appended at the end of a lane's section by `/speckit-review-implementation`.
- **Every merge to `master` deploys** (`.github/workflows/backend.yml`). B1's contract PR is additive and queues no push. B2's diff must deploy on its first day, because the 3 clean days count from it.

| Section | Spec story | Story label | Branch | Folders |
| --- | --- | --- | --- | --- |
| Lane B1 | User Story 1 (P1) | `[US1]` | `d07-b1` | `backend/` except `backend/app/adapters/`, `backend/tests/adapters/`, `backend/tests/fixtures/`. Regenerated clients only in T026 |
| Lane B2 | User Story 4 (P4) | `[US4]` | `d07-b2` | `infra/`, `.github/`, `backend/app/adapters/`, `backend/tests/adapters/`, `backend/tests/fixtures/` |
| Lane A | User Story 3 (P3) | `[US3]` | `d07-a` | `admin/` |
| Lane M | User Story 2 (P2) | `[US2]` | `d07-m` | `app/` |

Every lane may also edit `docs/runbooks/` for its own parts and its own section of `docs/owner-actions.md` (FR-070, FR-071).

## Format: `[ID] [P?] [Story] Description`

- **[P]**: can run in parallel (different files, no dependency on an unfinished task).
- **[USn]**: the spec story the task belongs to.
- Paths are repo-relative.

## Dependencies & execution order

### Between lanes

```text
T001–T002 (006's doc corrections + this spec, on master) ─▶ all lanes
 ├─▶ B1 T005–T026 (0010 + endpoints + contract PR) ─▶ A T055 on, M T071 on, B2 T047–T049
 ├─▶ B2 T045 (Severity + digest, default WARNING) merged ─▶ B1 T030 (callers pass severity)
 │     └─▶ B1 T030 merged ─▶ B2 T050 (ast test on, last task of the day)
 ├─▶ B2 T047 (bridge diff) deployed ─▶ 3 daily rows ─▶ owner approves ─▶ T054 retires the bridge
 │     (needs B1's T025 `retire-source` CLI). If the 3 clean days aren't there by close, T054 stays open past D7
 ├─▶ owner T034 (006 T059, API-Football checks) ─▶ B2 T035–T039. If it isn't done, the rest of the day goes on
 └─▶ M T091 (new PWA and Android test build out) ─▶ Done check
```

### Inside each lane

Tests first, seen failing, then code. The tasks are in order unless marked [P].

### Parallel examples

- **B1:** T006–T015 are separate test files. T019 (sync), T020 (search) and T024 (presets) touch different modules once T016–T018 are in.
- **B2:** T041–T044 are separate test files. T046 (health) and T048 (report CLI) share nothing.
- **A:** T057–T061, then A11 (T064) and A13 (T066) touch different folders from the merge dialog (T062).
- **M:** T072–T079. S14 (T083–T085), S11 (T086) and the switcher (T087–T088) touch different feature folders.

### Requirement coverage

| Requirements | Tasks |
| --- | --- |
| FR-001 | T001, T003, T004, T034–T040, T055, T070, DC-006 |
| FR-010–FR-014 | T005, T006, T007, T016–T019, T033, T072, T073, T080, T081 |
| FR-020–FR-024 | T008, T017, T018, T020, T074, T076, T083–T085 |
| FR-030, FR-031 | T009, T018, T021, T075, T077, T086–T088 |
| FR-032 | T027, T029, T031 |
| FR-033–FR-035 | T010–T012, T018, T022, T023, T079, T089 |
| FR-036 | T005, T013, T024, T059, T064 |
| FR-037–FR-039 | T014, T025, T043, T044, T047–T049, T052, T054, T060, T066 |
| FR-040, FR-041 | T028, T030, T041, T042, T045, T046, T050, T052 |
| FR-050, FR-051 | T057, T058, T062, T063 |
| FR-052 | T059, T064 |
| FR-053 | T002, T061, T065 |
| FR-054 | T067, T069 |
| FR-060 | T074, T076, T077, T083–T085 |
| FR-061 | T075, T086 |
| FR-062 | T077, T087, T088 |
| FR-063 | T072, T073, T078, T080–T082 |
| FR-064 | T076, T077, T090 |
| FR-070, FR-071 | T002, T031, T032, T051, T053, T068, T091 |

## Implementation strategy

1. **Contract first.** T026 unblocks A and M, and B2's diff and retired skip. It changes nothing a fan sees and queues no push.
2. **The bridge diff on day one** (T047, T052). Every day it isn't deployed is a day the retirement waits.
3. **MVP of the day:** Lane B1 alone gives the < 5 KB delta sync and Arabic-variant search on the API, which the done check measures.
4. **Deploy order** ([plan](plan.md#order-of-work)): B1, then B2 with a beat restart for `bridge-diff` and `alert-digest`, then the admin, then the PWA and Android build.
5. **If the day runs late (§5.3):** cut A11's preset writes first (the existing read and the hidden names stay), then S11.3's competition search, then the cache review's dataset additions (T029 items 2). The sync, search, merges, the diff and the severities don't move.

---

## Before lanes start

- [X] T001 Planning session: apply 006's FR-071 corrections, still not on `master` (006 T002, carried): `docs/product-business.md` §11 gains the approved copy from 006's spec Assumptions (channels with more than one, channels removed, own goal, shootout, correction) and S3 gains 006 FR-060's note; `docs/system-design.md` §6.7's goal bar becomes per goal (006 [R1](../006-d06-notifications-and-live-center/research.md#r1-the-goal-bar-judged-per-goal)), §6.8's key example becomes 006 R4's keys with the first-channel exception and the `channel_<id>` and `announcement_<id>` tags, and §6.8's `final_score` row says a finish at the limit sends nothing; `docs/delivery-plan.md`'s D6 brief takes `0009` and `api_football`. Check each against `master` first, and skip what's already there.
- [ ] T002 Planning session, with the owner's merge: commit T001, this spec folder and the D7 doc edits already in the working tree (O8 in `docs/product-business.md` S12 and A12, `docs/delivery-plan.md`'s D7 and D8 rows, `docs/owner-actions.md`'s O8 row, `docs/system-design.md` §6.3.2's sync row and §6.5's merge note) to `master` through one PR, so lane branches cut from `origin/master` have them.

---

## Lane B1

**Goal:** the app's channel table updates by a small delta, one search finds every kind of entity however its Arabic is spelled, and editors can merge duplicates and edit presets through the admin API.

**Independent test:** on the snapshot, a full sync then one changed and one deleted carriage give a delta of 1 upsert + 1 ID under 5 KB gzipped; every SD §6.2.4 variant of 50 names finds the same first hit; a team merge moves matches, follows and aliases and leaves one audit row ([quickstart B1](quickstart.md#lane-b1)).

### Carried from 006 (B1)

- [ ] T003 [US1] (006 T041) Prove 006's SC-002 and SC-008, **with the owner's approval of a window with no live match**, because it touches the production database and `FCM_DRY_RUN` stops every real push while it's on. Seed 50,000 devices with a `loadtest-` token prefix, send to `all` with a goal row arriving mid-send, then delete only that prefix and turn `FCM_DRY_RUN` off. Record the finish time (≤ 10 minutes), the goal's wait (≤ 60 s) and VPS-2's load in `docs/load-tests/` ([load-testing](../../docs/runbooks/load-testing.md#the-all-devices-send-sc-002-sc-008)).
- [ ] T004 [US1] (006 T042) On the deployed hosts, walk [006 quickstart B1](../006-d06-notifications-and-live-center/quickstart.md#lane-b1)'s live points: `PUSH_TYPES_OFF` taking effect within a minute, a row showing as cancelled, and a frequency saved and set back within the hold on [the test channel](../006-d06-notifications-and-live-center/quickstart.md#the-test-channel), never a real one, writing nothing public.

### Facts to check first (B1)

- [X] T005 [US1] Check the plan's three facts and write the answers in a "Lane B1 facts" note at the end of this section before T006:
  - whether `kind = 'terrestrial'` rows appear in `/v1/satellites/{id}/channels` today (`backend/app/services/satellites.py`). If they do, the sync includes them too, so S5.2 offline lists what it lists online ([R2](research.md#r2-what-a-sync-row-carries-and-what-counts-as-deleted));
  - whether `match_custom_broadcasts` (or anything else) has a foreign key to `broadcast_presets`. If one does, `DELETE` refuses a preset in use with `409 broadcast_preset_in_use`, documented and added to the error codes ([R7](research.md#r7-lists-for-a11));
  - the starting `word_similarity` threshold of 0.4, which T008's 50-name test tunes ([R3](research.md#r3-search)).

### Contract and endpoints: tests first (B1)

- [X] T006 [US1] In `backend/tests/db/test_0010_sync_search_merge.py`, test upgrade and downgrade on an empty database and on the snapshot fixture, per [data-model.md](data-model.md):
  - `channels.sync_xid` is `xid8 NOT NULL`, every row is backfilled, and `channels_sync_idx (sync_xid, id)` exists;
  - trigger `channels_set_sync_xid` sets `sync_xid` on insert, and on update **only** when one of `name, display_name, logo_asset_id, category, kind, satellite_id, frequency_mhz, polarization, symbol_rate, frequency_note, access, provider, package, beam, country, frequency_changed_at, deleted_at, placeholder_source` changes (an update to `sort_order` alone leaves it);
  - `satellites.name_norm` is generated as `ar_normalize(coalesce(name_ar,'') || ' ' || coalesce(name_en,''))`;
  - GIN `gin_trgm_ops` indexes exist on `team_aliases.alias_norm`, `competition_aliases.alias_norm`, `channel_aliases.alias_norm`;
  - `merged_entities` has `entity CHECK IN ('team','channel')`, `PRIMARY KEY (entity, old_id)`, `survivor_id NOT NULL` with no FK, and `merged_by` → `admin_users ON DELETE SET NULL`;
  - `sources.retired_at timestamptz` is nullable;
  - `bridge_diff_reports` has `day date PRIMARY KEY` and `clean`, `counts`, `gaps`, `explained` all `NOT NULL`;
  - the downgrade drops only these, and the D6 release's queries still run after upgrade.
- [X] T007 [P] [US1] In `backend/tests/api/test_channels_sync.py`, test [the sync](contracts/public-api.md#get-v1channelssynccursor):
  - no cursor: every live satellite carriage on every satellite exactly once across pages of ≤ 500, `more: true` until the last page, no `deleted_ids`, and no platform, broadcaster or placeholder row;
  - a row edited and another soft-deleted since the cursor: 1 upsert and 1 deleted ID; a row edited then deleted: only in `deleted_ids`; a deleted row restored: an upsert;
  - a kind change to platform and a lost `satellite_id`: in `deleted_ids`; a gained `satellite_id`: an upsert;
  - **a transaction opened before a sync's last page and committed after it is in the next sync** (two sessions, the `xmin` floor of [R1](research.md#r1-the-sync-cursor)); a row may repeat, none is skipped across a page boundary with equal `sync_xid`;
  - an up-to-date cursor (no `after`) with nothing new: an empty page whose `next_cursor` is the request's cursor, and the same request with its `ETag` gives `304`; a continuation cursor (with `after`) that finds nothing still gets a fresh floor ([R1](research.md#r1-the-sync-cursor));
  - a cursor 31 days old still decodes and gets every carriage soft-deleted since it in `deleted_ids`, because soft-deleted rows are kept (FR-012);
  - a garbled cursor, a cursor over 200 characters and one with an old `v`: `400 sync_reset`;
  - sizes (SC-001, FR-013): one changed carriage < 5 KB gzipped, an empty page < 1 KB;
  - `SyncCarriage` has exactly the fields of [the contract](contracts/public-api.md#get-v1channelssynccursor), with `satellite_id` and no `kind`, enough for S5.2 and S6 offline (FR-014).
- [X] T008 [P] [US1] In `backend/tests/api/test_search.py` and `backend/tests/unit/test_arabic.py`, test [search](contracts/public-api.md#get-v1searchqtypeslimit):
  - each SD §6.2.4 normalization (أ/إ/آ/ٱ → ا, ى/ئ → ي, ؤ → و, ة → ه, tashkeel, tatweel, punctuation, Latin case) in the SQL `ar_normalize` and in `app/domain/arabic.ar_normalize`, giving the same string (FR-021);
  - **the 50-name test (SC-002):** 50 names sampled from the snapshot across the five types, each variant gives the same first hit as the plain form; the threshold is the named constant this test tunes;
  - «الزملك» finds الزمالك among teams; «قناه» finds «قناة»; «beIN» matches case-insensitively;
  - grouping: every key present, exact then prefix then similarity then id, 5 per type by default, `types` limiting the groups, `limit` up to 20 only with `types`;
  - excluded: hidden channel names, placeholders, soft-deleted rows, other-sport competitions; a merged duplicate's old name finds the survivor once;
  - channel hits de-duplicated by `name_norm`, naming the representative carriage per [R3](research.md#r3-search); `subtitle` per type;
  - `q` of 1 character, 65, only spaces or only punctuation: `422 search_query_invalid`;
  - the cache key uses the normalized `q`, so «الأهلي» and «الاهلي» share one entry; the route is rate-limited.
- [X] T009 [P] [US1] Test the additive reads:
  - in `backend/tests/api/test_rights_holders.py`, `RightsHolder` carries `competitions_preview` (≤ 4, `sort_order`, with logos), `competitions_count` and `package_count` (rows in `rights_holder_carriages`), under both filters and none; `RightsHolderDetail.carriages[]` carries `package`;
  - in `backend/tests/api/test_other_sports.py`, `meta.sports` lists every sport with matches in `from…to` whatever `sport` is, football even at 0, and no `sport` still returns football only (006 FR-022).
- [X] T010 [P] [US1] In `backend/tests/admin/test_merge_teams.py`, test [the team merge](contracts/admin-api.md#merges-research-r6-data-model):
  - preview: the counts, matches (capped at 200, `side`), aliases to add, external IDs moved and dropped, conflicts; `200` with conflicts; no lock and no write; the `ETag` is the `merge_etag`;
  - commit, every row of [data-model "Team"](data-model.md#team-duplicates-d-survivor-s): matches repointed, `team_external_ids` moved with the same-source duplicate dropped, `team_competitions` unioned, `livesoccertv_teams` repointed, aliases repointed plus `('manual', D.name_norm, '', S)`, follows with no duplicates for a device following both, `unresolved_names.target_id` and pending `notification_outbox` audiences rewritten, one `merged_entities` row per duplicate, duplicates deleted;
  - one `audit_log` row (`action='merge'`, `entity='teams'`, `entity_id` = survivor, diff `{merged_ids, counts}`); `teams` and `matches` bumped last; **0 outbox rows added**; the moved matches' `locked_fields` unchanged ([Complexity Tracking](plan.md#complexity-tracking));
  - refusals: `428` without `If-Match`; `409 edit_conflict` with `meta.stale_ids` after an edit between preview and commit; `409 merge_self_match` with `meta.match_ids`; `404 merge_entity_not_found` with `meta.ids` for a missing or already-merged ID; `422 validation_failed` for the survivor among duplicates, none, or more than 10;
  - roles: `editor` and `admin` may merge (FR-034).
- [X] T011 [P] [US1] In `backend/tests/admin/test_merge_channels.py`, test the channel merge per [data-model "Channel"](data-model.md#channel-same-kind-and-satellite_id): `match_channels` repointed, and where `(match, S)` exists the survivor's row kept with null commentators filled from the duplicate's and `is_hidden = S.is_hidden OR D.is_hidden`; colliding `match_channel_changes` dropped; `channel_frequency_changes` and `channel_aliases` repointed plus the alias added; follows, unresolved names and pending audiences as for teams; the duplicate soft-deleted and then reported in the sync's `deleted_ids`; the survivor's own fields untouched; `channels, satellites, matches` bumped; `409 merge_not_duplicates` for a different `kind` or `satellite_id`; no `channels_updated` outbox row.
- [X] T012 [P] [US1] Test merged IDs (FR-035): in `backend/tests/api/test_discovery_details.py`, `GET /v1/teams/<old>` and `/v1/channels/<old>` return `200` with the survivor's body and `meta.merged_from`, a 2-hop chain resolves, a 6-hop chain and an unmerged missing ID stay `404 team_not_found` / `channel_not_found`; in `backend/tests/devices/test_follows.py`, `PUT /v1/devices/me/follows` with a merged team and channel ID stores the survivors with no duplicates and returns the stored set.
- [X] T013 [P] [US1] In `backend/tests/admin/test_broadcast_presets.py`, test [the preset writes](contracts/admin-api.md#broadcaster-presets-research-r7): `GET` items carry `version`; `POST` `{name: Name120, logo_asset_id?}` → `201`, `409 already_exists` on a used name, a card-sharing label refused; `PATCH` and `DELETE` need `If-Match` (`428`, `409 edit_conflict` when stale), `404 broadcast_preset_not_found`; each write audits and bumps `broadcast_presets, matches`; `editor` allowed. Hidden names keep their existing tests in `test_lists.py`.
- [X] T014 [P] [US1] Test retiring a source: in `backend/tests/admin/test_sources.py`, `SourceItem.retired_at`, and `check_runnable` refusing a retired source so `POST /sources/legacy/run` and `/resume` get `409 source_retired` with no audit row and no queued run; in `backend/tests/auth/test_cli_sources.py`, `retire-source legacy` sets `retired_at`, writes an audit row (`entity='source'`, diff `retired_at`) and bumps `sources`, a second run is a no-op, `unretire-source` clears it, and an unknown name exits non-zero.
- [X] T015 [P] [US1] In `backend/tests/contract/test_public_contract.py`, `test_admin_contract.py` and `test_admin_routes_have_roles.py`: the new routes are in the exported documents with examples; every new route has a role; the error codes `sync_reset`, `search_query_invalid`, `merge_self_match`, `merge_not_duplicates`, `merge_entity_not_found`, `broadcast_preset_not_found`, `source_retired` are documented on their routes; no admin route is on the public app.

### Contract and endpoints: implementation (B1)

- [X] T016 [US1] Write `backend/alembic/versions/0010_sync_search_merge.py` (revises `0009`), expand-only, per [data-model.md](data-model.md), backfilling `sync_xid` in one `UPDATE`. T006 passes.
- [X] T017 [US1] Add `Channel.sync_xid`, `Satellite.name_norm` (computed, read-only), `MergedEntity`, `Source.retired_at` and `BridgeDiffReport` to `backend/app/db/models.py`.
- [X] T018 [US1] Add the schemas and examples: `SyncCarriage`, `ChannelSyncPage`, `SearchHit`, `SearchResults`, the three `RightsHolder` fields, `package` on detail carriages, `meta.sports` and `meta.merged_from` in `backend/app/schemas/public.py`; `MergeRequest` (`duplicate_ids` 1–10, survivor not among them), `MergePreview`, `MergeResult`, `BroadcastPresetCreate` / `Patch`, `version` on preset items and `SourceItem.retired_at` in `backend/app/schemas/admin.py` and `admin_examples.py`; the new codes in `backend/app/api/errors.py`.
- [X] T019 [US1] Write `backend/app/services/channel_sync.py` (the cursor codec with `v`, the keyset page on `(sync_xid, id)` with the floor, the floor read before a pass's first page (`pg_snapshot_xmin(pg_current_snapshot())`, carried in the continuation cursor and handed out by the last page), an up-to-date cursor that finds nothing returned unchanged, the deleted rule of [R2](research.md#r2-what-a-sync-row-carries-and-what-counts-as-deleted)) and `GET /v1/channels/sync` in `backend/app/api/public/channels.py`, route id `channels_sync`, TTL 300 s, datasets `channels`, cursor in the key. T007 passes.
- [X] T020 [US1] Write `backend/app/services/search.py` (one bound query per type, `UNION ALL`, aliases through `alias_norm`, the `<%` operator with the named threshold, the representative carriage) and `backend/app/api/public/search.py`, registered on the public app with the router's `rate_limit`; route id `search`, TTL 300 s, datasets teams, competitions, channels, commentators, satellites; the user's text only ever a bound parameter. T008 passes.
- [X] T021 [US1] Add the rights fields in `backend/app/services/catalog.py` (one grouped query, no N+1) and `meta.sports` in `backend/app/services/matches.py` and `backend/app/api/public/matches.py`, counted in the same cached response. T009 passes.
- [X] T022 [US1] Write `backend/app/services/admin/merge.py` (preview; commit in one transaction in [R6](research.md#r6-merges)'s order, with `FOR UPDATE` and the recomputed etag, the moves of the data-model tables, aliases, `merged_entities`, delete or soft-delete, one audit row, the bumps last) and the four routes in `backend/app/api/admin/teams.py` and `channels.py` with `require_editor`. T010 and T011 pass.
- [X] T023 [US1] Resolve merged IDs in `backend/app/services/teams.py` and `channels.py` (chain up to 5 hops, survivor body with `meta.merged_from`) and map them in `backend/app/devices/follows.py` before storing, returning the stored set. T012 passes.
- [X] T024 [US1] Add the preset writes to `backend/app/services/admin/lists.py` and `backend/app/api/admin/lists.py` through `writer.py`. T013 passes.
- [X] T025 [US1] Add `retired_at` to `backend/app/services/admin/sources.py`, the `source_retired` refusal in its `check_runnable` (which run and resume call), and `retire-source` / `unretire-source` in `backend/app/cli.py` (audited, bumping `sources`). T014 passes.
- [X] T026 [US1] Run `uv run python -m app.cli export-openapi`, regenerate both clients unedited, run the `oasdiff` check and open the contract PR. T015 passes. **The owner reviews the migration and contract before merge.** Tell A, M and B2 when merged.

### Cache review and alert severities (B1)

- [X] T027 [P] [US1] In `backend/tests/api/test_cache.py`, test [R10](research.md#r10-the-cache-review-fr-032): `/v1/commentators/{id}` is stored in Redis on the second call (route id `commentator_detail`); `competition_detail` reads `commentators, satellites`; `channel` reads `commentators`; `channels_sync` and `search` keys and datasets as in T019 and T020; a team merge and a channel merge change the `ETag` of every route that shows them within 60 s (spec scenario 9).
- [X] T028 [P] [US1] In `backend/tests/live/test_problems.py`, `test_tasks.py`, `test_capture.py` and `backend/tests/notifications/test_dispatcher.py`, test every B1 alert's severity per [R9's table](research.md#r9-alert-routing): `both_down` and the push problem critical; capture heartbeat, `format:` / `down:` / `unknown_status:`, per-match `disagree` / `stuck` / `fulltime` / `stale` and `robots:` warning; every `_CLOSED` recovery and the capture CLI's start, end and returns info; the dispatcher still doesn't fail when `send_alert` returns `False`.
- [X] T029 [US1] Apply the cache fixes in `backend/app/api/public/commentators.py`, `competitions.py` and `channels.py`. T027 passes.
- [X] T030 [US1] **After B2's T045 is on `master`:** pass `severity=` at every B1 call site: carry it from `open_problem` / `close_problem` in `backend/app/live/problems.py` (closings are `INFO`) through `backend/app/live/tasks.py` (:151, :189) and `robots_check.py`; `backend/app/live/capture.py` and `cmd_capture_live` in `backend/app/cli.py`; `CRITICAL` in `backend/app/notifications/dispatcher.py` (:685). T028 passes. Tell B2 when merged, for T050.

### Ops and validation (B1)

- [X] T031 [US1] Update `docs/runbooks/response-cache-and-limits.md` (the route-by-route table of [R10](research.md#r10-the-cache-review-fr-032), the sync and search limits, `sync_reset`), `docs/runbooks/database-migrations.md` (revision `0010`), and write `docs/runbooks/content-merges.md` (when to merge, what moves, what can't be undone, finding a merge in A17, manual recovery from `merged_entities` and the audit diff). Keep `docs/runbooks/README.md` pointing to them.
- [X] T032 [US1] Add D7 · Lane B1 to `docs/owner-actions.md`: the migration and contract review (T026), the load-test window (T003), the quickstart walk (T004), the p95 timing (T033); keep "Open now" current.
- [ ] T033 [US1] After deploy, on the host: time 20 uncached and 20 cached `/v1/search` calls and record p95 in the PR (SC-003: < 400 ms, < 150 ms); record the sizes of a full sync, a one-change delta and an empty delta (SC-001).

### Lane B1 facts

Checked on `d07-b1` at 3217548, 2026-12-11 (T005).

- **Terrestrial rows are in the sync.** `list_satellite_channels` in `backend/app/services/satellites.py` filters on `satellite_id`, `deleted_at IS NULL` and `placeholder_source IS NULL` only, with no `kind`. So `/v1/satellites/{id}/channels` lists `kind = 'terrestrial'` rows (DVB-T2 multiplexes on the "DVB T2" row) today. The sync's upserts are every live, non-placeholder row with a `satellite_id` (`satellite` and `terrestrial`), so S5.2 offline lists what it lists online. R2's exclusion of terrestrial rows isn't applied. A terrestrial row has `frequency: null` and its `frequency_note`. Platforms (no satellite) are still never upserts.
- **No foreign key to `broadcast_presets`.** `match_custom_broadcasts` copies `label` and has its own `logo_asset_id`; nothing in `0001`–`0009` references `broadcast_presets`. `DELETE /broadcast-presets/{id}` has no in-use check, and there is no `broadcast_preset_in_use` code.
- **Threshold: 0.5, not 0.4.** At 0.4, unrelated names came in: «الاهلي» → «الاتحاد السكندري» (`word_similarity` 0.43), «ريال مدريد» → «ريال سوسيداد» (0.45). At 0.5, one wrong or missing letter on a 5+ letter name still scores enough («الزملك» → «الزمالك» 0.57, «بيرميدز» → «بيراميدز» 0.55, «اهلي» → «الاهلي» 0.6), and «ابو ظبي» → «أبوظبي» scores exactly 0.5. `WORD_SIMILARITY_THRESHOLD = 0.5` in `backend/app/services/search.py`; the 50-name test (every visible fixture name plus seeded ones across the five types, over 500 variants) passes at it.

Decisions made while implementing, for the reviewers and the other lanes:

- **The sync's floor is the `xmin` read before a pass's first page**, carried in the continuation cursor, not the last page's (R1, T019). A transaction open during the first page whose rows sort behind the pass's position, and that commits before the last page, sits below the last page's `xmin` and would never be sent. `test_the_floor_is_taken_at_a_passs_first_page_not_its_last` covers it. **Approved by the owner on 2026-12-12; R1 now says so.**
- **`0010`'s backfill turns `channels_set_updated_at` off for its one `UPDATE`**, so no channel's `updated_at` moves on deploy.
- **`retire-source` audits as entity `source`**, the entity of A13's run, pause and resume rows and the one A17 labels («مصدر»), so A17 shows a source's changes together. **The owner kept `source` on 2026-12-12**; T014 and `contracts/bridge-and-alerts.md` step 2 (now with the VPS-1 `dc run --rm cli` command) say so.
- **`DELETE /broadcast-presets/{id}` answers `200` with the envelope** (`data: null`), like every other admin `DELETE`, not `204`. `contracts/admin-api.md` now says so.
- **The body error is `422 validation_error`**: the contract's `validation_failed` was the helper's name, not the code. `contracts/admin-api.md` now says so.
- **Merge refusals on the preview.** Only `merge_self_match` is a preview conflict (`200`, listed). An ID missing or already merged (`404 merge_entity_not_found`) and non-duplicates (`409 merge_not_duplicates`) are refused on preview and commit alike, and teams of another `sport` are `merge_not_duplicates` (FR-034; teams do have a `sport` column, unlike R6 says). `contracts/admin-api.md` now says so.
- **Search:** a `q` over 256 characters as typed is `422 search_query_invalid` too, like one over 64 once normalized.
- **T026 without a PR:** per the orchestrator, the contract is committed on `d07-b1` and merged into the spec branch by it; the owner reviews `0010` and the contract before the spec branch reaches `master`.

### Review fixes (round 1)

Tasks from `reviews/b1-round-1.md`.

- [ ] B1-R1-1 Make a merge's aliases resolve for every importer and the live poller. Today `backend/app/services/admin/merge.py` (`ALIAS_SOURCE = "manual"` at :65, `_add_aliases` at :361-396) writes each duplicate's name as one alias with `source = 'manual'`. Every resolver reads only its own source's aliases (`WHERE source = :source` in `backend/app/adapters/resolve.py:40-48`, :191, :217, :241-250, and `backend/app/live/links.py:34`), and the duplicate itself is deleted or soft-deleted. So after a merge, the duplicate's spelling resolves to nothing: it goes back to `unresolved_names`, and live readings using it are never linked. First ask the owner which design to use: the merge writes one alias row per name-resolving source, or `resolve.py` falls back to `manual` aliases after the source's own. The second is Lane B2's folder, so ask B2 to make it. Either way, update data-model "Merge: what moves", research R6 step 3 and `docs/runbooks/content-merges.md:28`. After the fix, a team merge and a channel merge leave `resolve_team` and `resolve_channel`, called for a name-based source with the duplicate's name, returning the survivor. Add a test that fails before the fix. (HIGH, per FR-033)
  - **Decided by the orchestrator (2026-12-12): Lane B2 implements the fix in `backend/app/adapters/resolve.py`**: the resolvers fall back to `manual` aliases after the importer's own source (`live/links.py` goes through `resolve_team`, so it follows). No migration or contract change. B1's test is in: `backend/tests/admin/test_merge_resolution.py` merges a team and a channel, then resolves the duplicate's old name for `yallakora` and `livesoccertv`; it failed at the final resolve until B2's change (`f0fd4a3`, merged into the spec branch as `5d5aa0e`) reached `d07-b1`; the strict xfail is off and both tests pass. `docs/runbooks/content-merges.md`'s alias line says how the importers find the survivor. Still open, for the planning session (spec documents, outside lane B1's folders): data-model "Merge: what moves" and research R6 step 3.
- [X] B1-R1-2 Bump the mapped entity's dataset in `map_name` in `backend/app/services/admin/unresolved_names.py` (:35, :262-273). Today an A13 mapping writes a team, competition or channel alias but bumps only `unresolved_names` (plus `matches`). `/v1/search` reads those alias tables, but its `ETag` keys on `teams`, `competitions`, `channels`, `commentators` and `satellites` (`backend/app/api/public/search.py:25`, :64). So the search keeps serving its stored response (300 s in Redis, `304` for apps that revalidate) until some unrelated edit. After the fix, mapping a name also bumps `teams`, `competitions` or `channels` by the row's kind. Add the dependency to the cache-review table in `docs/runbooks/response-cache-and-limits.md`. Add a test that fails before the fix: mapping a name in A13 changes `/v1/search`'s `ETag` for that name, and the search then finds the target. (HIGH, per FR-032 and US1 scenario 9)

---

## Lane B2

**Goal:** the bridge has the evidence to be retired and then stops, with every other source still running; alerts reach the owner's chat with the right sound, and recoveries arrive in one morning digest.

**Independent test:** with seeded rows, the diff marks each case per [the contract](contracts/bridge-and-alerts.md#daily-diff-opsbridge_diff-b2) and `report diff --days 3` exits by the rule; a retired source makes no `import_run`; one alert of each severity posts loud, silent, or into the digest ([quickstart B2](quickstart.md#lane-b2)).

### Carried from 006 (B2)

- [ ] T034 [US4] (006 T059) **Owner:** create the API-Football account, set `API_FOOTBALL_KEY` in VPS-2's `.env`, and make [the five checks](../006-d06-notifications-and-live-center/quickstart.md#before-lane-b2-builds-on-api-football). Save the response with no key in it to `backend/tests/fixtures/api_football/` for T036. **If check 1 fails, close T035–T039 with the decision recorded and leave the key unset, or build the adapter off if the owner prefers.**
- [ ] T035 [P] [US4] (006 T060) In `backend/tests/adapters/test_budget.py`, test: each attempt counts before it's sent, including retries and «تشغيل الآن»; over the budget raises `BudgetReached` and sends nothing; a Redis error sends nothing; the key expires after 48 h and is dated by the provider's reset; a simulated day never passes the budget (006 SC-009).
- [ ] T036 [P] [US4] (006 T061) From T034's fixture, test in `backend/tests/adapters/test_api_football.py` and `test_api_football_ingest.py`: `parse` as pure; only allowlisted leagues reach the resolver; FT, AET and PEN skipped; logos ignored; a non-empty `errors` in a 200 fails the run with the provider's message; a match is created only when both teams and the competition resolve; an unmatched name queues and creates no team or competition; another source's fields stay untouched; with no key, `stopped`, `not_configured`, 0 requests and no alarm; over budget, `stopped`, `budget_reached`; Redis failing, `failed`, `budget_unreadable`; **the key appears in no log, raw page or `import_runs.log`**.
- [ ] T037 [US4] (006 T062) Write `backend/app/adapters/budget.py`, with its hook in `_request`'s loop in `backend/app/adapters/fetcher.py`. T035 passes.
- [ ] T038 [US4] (006 T063) Write `backend/app/adapters/api_football.py`, with `SecretStr | None` and `require_*` settings in `backend/app/adapters/config.py`, and the header added at send time as `satair_bridge.py` does. T036 passes.
- [ ] T039 [US4] (006 T064) Register `api_football` in every place in [006's table](../006-d06-notifications-and-live-center/contracts/importers.md#registering-a-source), with a beat entry twice a day for today to +3.
- [ ] T040 [US4] (006 T066) Deploy and run `sporteventz` on the live host ([006 quickstart](../006-d06-notifications-and-live-center/quickstart.md#on-the-host)). Put the evidence in the PR: the `import_runs` row, other-sport matches with entries, 0 new teams, competitions or channels, `/v1/matches` still football only, and the A13 card. If T034 passed, do the same for `api_football`, and record that day's request count (SC-009).

### Alerts, diff and retirement: tests first (B2)

- [X] T041 [P] [US4] In `backend/tests/adapters/test_alerts.py`, test [the alert API](contracts/bridge-and-alerts.md#alert-api-backendappadaptersalertspy-b2): `CRITICAL` posts with sound; `WARNING` (and the default) posts with `disable_notification: true`; `INFO` is `RPUSH`ed to `alerts:digest:<Cairo date>` with a 72 h `EXPIRE` and not posted; Redis down on `INFO` posts at once silently and logs `alert_digest_fallback`; a token with a trailing newline returns `False` and logs `alert_not_sent` with the severity and no token, no exception; `ops.alert_digest` posts yesterday's lines as one silent message headed «ملخص التنبيهات · <date>», split at 4,096 characters, then `DEL`s, and an empty day posts nothing; the task holds `redis_lock`. Write the `ast` walk that fails on any `send_alert` call without `severity`, marked skip until T050.
- [X] T042 [P] [US4] In `backend/tests/adapters/test_health.py`, test: breaker opened and zero items are `WARNING`; their recoveries `INFO`; when `ysscores`, `livesoccertv` and `yallakora` all have `breaker_opened_at` set, one `CRITICAL` with `live_problems` key `fixtures_down`, not repeated, closed (`INFO`) when any one recovers.
- [X] T043 [P] [US4] In `backend/tests/adapters/test_bridge_diff.py` and `test_report.py`, on Postgres with rows seeded per case, test [the diff](contracts/bridge-and-alerts.md#daily-diff-opsbridge_diff-b2): a bridge-only match (`missing_matches`); fewer visible channels from `livesoccertv` + `manual` than from `legacy` (`fewer_channels`); a `legacy` unresolved team that day; explained gaps listed apart (a hidden bridge channel, a placeholder, a match an editor hid or moved); a postponed or cancelled match and other sports excluded; a snapshot `legacy` row before the window ignored; `clean` only when all three counts are 0; `gaps` capped at 200 per kind with exact counts; a re-run replacing the day's row; the info line's text both ways; `report diff --days N` exiting `0` only for N consecutive clean days ending yesterday or today, `1` otherwise, and writing nothing.
- [X] T044 [P] [US4] In `backend/tests/adapters/test_tasks.py`, test a retired source: `schedule_fetch` returns `{"skipped": "retired"}` with no `import_run`, for a beat slot and for a manual run alike; `ingest` refuses it with `source_retired`. (The admin's `check_runnable` refusal is B1's, in T014); a `legacy` run already in progress when it's retired finishes or fails cleanly and nothing it wrote is undone.

### Alerts, diff and retirement: implementation (B2)

- [X] T045 [US4] In `backend/app/adapters/alerts.py`, add `Severity` and `send_alert(text, *, severity=Severity.WARNING, client=None)` with the digest and fallback, plus a test entry point `python -m app.adapters.alerts test --severity <s>`; add `ops.alert_digest` to `backend/app/adapters/tasks.py` (`bind=True`, the base retry) and its beat entry at 05:30 UTC on `maintenance` in `backend/app/adapters/schedule.py`. T041 passes, except the skipped `ast` test. **Open this as its own small PR first**; tell B1 when merged, for T030. *(Done as its own commit on `d07-b2`, `feat(d07): alert severities and the morning digest`. The lanes now ship as one branch, so there is no separate PR.)*
- [X] T046 [US4] Pass severities in `backend/app/adapters/health.py` and add the `fixtures_down` critical check. T042 passes.
- [X] T047 [US4] **After B1's T026 is on `master`** *(built on B1's T026 as merged into the spec branch, `6aaa2b5`; it isn't on `master` yet)*: write `backend/app/adapters/bridge_diff.py` (the pure rules over rows and the query that feeds them) and `ops.bridge_diff` in `tasks.py`, with beat entry `bridge-diff` at `crontab(minute=30, hour=21)` UTC on `imports`, `bind=True`, the base retry and `redis_lock("lock:ops:bridge_diff")`, upserting one `bridge_diff_reports` row by `day` and sending the `INFO` line.
- [X] T048 [US4] Add the `diff --days N [--json]` subcommand to `backend/app/adapters/report.py`, read-only. T043 passes.
- [X] T049 [US4] Skip a retired source in `schedule_fetch` and refuse it in `ingest` (`backend/app/adapters/tasks.py`). T044 passes.
- [X] T050 [US4] **Last task of the day, after B1's T030 is on `master`** *(done after B1's T030, `053e821`, was merged into the spec branch, `173913a`)*: un-skip the `ast` test in `backend/tests/adapters/test_alerts.py` so every `send_alert` call must name its severity. It passes.

### Ops and validation (B2)

- [X] T051 [US4] Update `docs/runbooks/imports-and-sources.md` (the diff report and how to read it, retiring and unretiring a source, the bridge's rows after retirement), `source-alerts.md` (severities, the digest and its time, the fallback, the test command per severity), `uptime-kuma.md` §2 (the second, silent notification on `scrape-home`, and the "up" messages limit), `on-call.md` (the alert table with severities; the bridge fallback row once retired), `secrets.md` (removing `SATAIR_FIREBASE_PROJECT_ID` and `SATAIR_FIREBASE_API_KEY` at retirement, and putting them back). Keep `docs/runbooks/README.md` pointing to them. *(Retiring and unretiring is one section, B1's «Retire or unretire a source» in `imports-and-sources.md` (on `d07-b1`); B2's «The bridge's daily diff» there links to it and adds only the schedule side: the diff and how to read it, retiring, the bridge after retirement and bringing it back. `on-call.md` has the bridge fallback row and the diff line, `secrets.md` the `SATAIR_FIREBASE_*` removal and how to put them back, `source-alerts.md` the diff as an info line.)*
- [ ] T052 [US4] Deploy on the first day with a beat restart, then on VPS-2: see the first `bridge-diff` row (`dc exec worker-imports python -m app.adapters.report diff --days 1`), and send one test alert of each severity for the owner to check the sound, the silence and the next morning's digest (SC-006).
- [X] T053 [US4] Add D7 · Lane B2 to `docs/owner-actions.md`: the API-Football checks (T034), reading the three diff reports and approving the retirement, running `retire-source legacy` and removing the two settings, Kuma's second notification, and the severity checks; keep "Open now" current.
- [ ] T054 [US4] **Follow-up, may stay open after D7 merges (FR-038):** when `report diff --days 3` exits `0` and the owner approves, walk [the retirement steps](contracts/bridge-and-alerts.md#retirement-b1-cli-b2-schedule) 1–5 with the owner, and the next day check `report runs --hours 24` shows no `legacy` run while every other source's slots ran (SC-005). If the 3 clean days aren't there at D7's close, write the latest counts and the reason in D7 · Lane B2 of `docs/owner-actions.md` and leave this task open. If the bridge can't run at all, that's the logged reason and it stays off.


### Lane B2 decisions

Made while implementing T043–T049, for the reviewers and the other lanes:

- **Deviation: a day with no successful `legacy` run is not clean.** The contract says clean is "all three counts are 0". With no bridge run (`succeeded` or `partial`) that Cairo day, nothing was compared, so zero gaps prove nothing, and a stopped bridge would otherwise leave clean-looking days. A run that found no items doesn't count either (round 1 review, B2-R1-2, `f2c110e`): it keeps `status = 'succeeded'`, but health treats it as a failure (the zero-items warning) and it compared nothing. Its info line is «تقرير الجسر <date>: لم ينجح أي تشغيل للجسر، فلا مقارنة». `test_a_day_the_bridge_never_ran_is_not_clean` and `test_a_bridge_run_that_found_nothing_is_not_a_run` cover it. **Decided by the owner on 2026-12-12**; the zero-items extension follows from it.
- **`fewer_channels` is the contract's rule as written, with a known false positive.** A link keeps the importer that first linked it (`imported_by`), and LiveSoccerTV skips a channel that already has a row (`_reconcile_links` in `livesoccertv_links.py`). The bridge reads today to +3 and LiveSoccerTV 48 h, so the bridge usually links first, and a channel LiveSoccerTV also lists isn't counted for the pipeline. The count lives in `bridge_diff.pipeline_count` alone, so counting those links later (LiveSoccerTV recording what it listed) changes one function. **Decided by the owner on 2026-12-12:** ship it as written; the runbook says how to judge each line by hand.
- **"A match an editor hid or moved"**: matches have no hidden flag, so it is a bridge-only match with a manual status (`why: manual_status`) or `kickoff_at` locked (`why: moved`).
- **The bridge's own ysscores id doesn't count as ysscores knowing a match.** The bridge stores the old app's `ysMatchId` as an ysscores external id with no URL; ysscores' own run always stores the match page's URL.
- **A retired bridge gets no diff row and no line**, so `report diff` shows those days as `no report`. `report runs` reads a retired source's slots after `retired_at` as `retired`, not missing, so SC-005's check exits `0`.
- **`ingest` refuses a retired source before writing a run row**, and logs `ingest_refused` with `why: source_retired`; a run already ingesting when the source is retired finishes normally.

### Review fixes (round 1)

These tasks come from [reviews/b2-round-1.md](reviews/b2-round-1.md) (approved with notes), plus B1's HIGH finding B1-R1-1, which the orchestrator gave Lane B2 because the fix is in `backend/app/adapters/resolve.py`.

- [X] B1-R1-1 [US4] Make every alias lookup in `backend/app/adapters/resolve.py` (`TEAM_ALIAS_SQL`, `COMPETITION_ALIAS_SQL`, `CHANNEL_ALIAS_SQL`, `_team_alias`) read the importer's own source, then `manual`, with the own source winning: a team or channel merge writes the duplicate's name as a `manual` alias of the survivor (R6), and until now no importer, nor the live poller's `resolve_team`, read it. A team's competition scope comes first (this competition, own then `manual`; then any competition, own then `manual`). Tests in `backend/tests/adapters/test_resolve.py` and `test_livesoccertv_links.py`: an own-source alias beats a `manual` one; a `manual` alias resolves for any source; another importer's alias still doesn't apply; a soft-deleted channel's alias is still ignored. *(`f0fd4a3`)*
- [X] B2-R1-1 [US4] Retry a critical or warning post that fails for a passing reason (a transport error, `429`, `5xx`) in `backend/app/adapters/alerts.py`, after 1 s and 3 s, logged as `alert_retry`; a `400`–`404` isn't retried; the digest leaves the retry to its task. The "one alert per problem" state in `health.py` is still written before the post: the breaker's columns also pause the source, and an "unsent" state would need a new column or queue, so `source-alerts.md` says how to find a lost alert. *(`d1a861e`)*
- [X] B2-R1-2 [US4] Count only bridge runs with `items_found > 0` in `BRIDGE_RUNS_SQL` (`backend/app/adapters/bridge_diff.py`), extending the owner's no-run rule (Lane B2 decisions, owner-actions). *(`f2c110e`)*
- [X] B2-R1-3 [US4] Make `python -m app.adapters.alerts test` print why nothing was sent (`why`, `status`, `error`, never the token), and say when an info line fell back to a silent post; `source-alerts.md` lists each output. *(`850b21e`)*
- [X] B2-R1-4 [US4] Remove the two-PR window from `source-alerts.md` and `on-call.md`, and replace B2's merge-order items and "Open now" text in `docs/owner-actions.md` with the deploy order. *(the `docs(d07)` commit after `6621296`)*
- [X] B2-R1-5 [US4] Drop `send_alert`'s `WARNING` default and type `health.record_run`'s `alert` and `notify` with the `AlertSender` protocol, so mypy refuses a call without a severity. *(`6621296`)*
- [ ] B2-R1-6 to B2-R1-12 (LOW) [US4] Left for a later round, except the doc lines fixed in the same pass: `README.md`'s two Telegram notifications and the `monitoring.md` row (B2-R1-10), `imports-and-sources.md`'s "until the owner decides" (B2-R1-10), and T054's "the bridge can't run at all" case (B2-R1-11).

---

## Lane A

**Goal:** an editor merges duplicate teams and channels from their tables with a preview and a typed confirmation, and maintains broadcaster presets and hidden names in A11. A12 isn't built, and a retired source reads as retired.

**Independent test:** with MSW, select two teams → survivor → preview → «دمج» → counts; a conflict blocks and a stale preview reloads; A11 adds, renames and deletes a preset ([quickstart A](quickstart.md#lane-a)).

### Carried from 006 (A)

- [ ] T055 [US3] (006 T086) Compare A15, A16, A17, A8's «سجل التردد» and A13's stopped runs with their boards at 1440 and 1024 in both themes and attach the screenshots to the PR; walk [006 quickstart A](../006-d06-notifications-and-live-center/quickstart.md#lane-a) over WireGuard after deploy.

### Setup (A)

- [X] T056 [US3] Until B1's T026 merges, build against the Prism mock of the frozen admin document. Then rebase, run `pnpm orval`, register every new operation in `admin/src/api/http.ts` `responseSchemas`, and add `merge_self_match`, `merge_not_duplicates`, `merge_entity_not_found`, `broadcast_preset_not_found` and `source_retired` to `ErrorCode` and `errorCopy` in `admin/src/i18n/ar.ts`.

### Tests first (A)

- [X] T057 [P] [US3] In `admin/src/features/merge/MergeDialog.test.tsx` (Vitest + MSW), test [the dialog](contracts/admin-screens.md#merge-tool-a5-teams-a8-channels): select → survivor radio cards (first selected default) → preview with counts, matches, aliases, dropped external IDs → `ConfirmDialog` phrase «دمج» → result with counts; a conflict keeps the next step disabled; `409 edit_conflict` says the data changed and reloads the preview; `merge_self_match` and `merge_not_duplicates` show their Arabic copy and stay on the preview; the commit sends the preview's `ETag` as `If-Match`; afterwards the selection resets and the teams or channels and matches queries are invalidated.
- [X] T058 [P] [US3] In `admin/src/features/teams/TeamsPage.test.tsx` and `admin/src/features/channels/ChannelsPage.test.tsx`: the bulk «دمج» appears for 2–11 selected rows; on channels it's disabled with a tooltip when the rows differ in satellite or kind; the "no merge tool" note is gone.
- [X] T059 [P] [US3] In `admin/src/features/lists/ListsPage.test.tsx`, test [A11](contracts/admin-screens.md#a11-lists-lists): presets add (name + optional logo), rename and delete with `If-Match` from `version` and a destructive `ConfirmDialog` with no phrase; hidden names add and remove with the explanation «القنوات في هذه القائمة لا تظهر على أي مباراة»; empty, loading and error-with-retry states per section.
- [X] T060 [P] [US3] In `admin/src/features/sources/`'s tests, a source with `retired_at` shows «متوقف نهائيًا · <date>», no run or resume button, no failing colour and no sparkline.
- [X] T061 [P] [US3] In `admin/src/features/shell/`'s tests, the nav has `/lists` and no `feeds` entry, and `/feeds` has no route (O8).

### Implementation (A)

- [X] T062 [US3] Build `MergeDialog` and its hooks in `admin/src/features/merge/`, parameterized by entity, with the matches list virtualized. T057 passes.
- [X] T063 [US3] Turn on `selectable` and `bulkActions` in `admin/src/features/teams/TeamsPage.tsx` and `admin/src/features/channels/ChannelsPage.tsx`, open `MergeDialog`, and remove the note at `TeamsPage.tsx:13` and `ar.ts:393`. T058 passes.
- [X] T064 [US3] Build A11 in `admin/src/features/lists/` (RHF + Zod forms, the existing media upload for logos, the existing hidden-name hooks) and add `/lists` to `admin/src/app/App.tsx`. T059 passes.
- [X] T065 [US3] Remove `feeds` from `admin/src/features/shell/navigation.ts` and its `ComingSoon` route. T061 passes.
- [X] T066 [US3] Show the retired card in `admin/src/features/sources/`. T060 passes.

### Validation (A)

- [X] T067 [US3] Run `pnpm orval && pnpm typecheck && pnpm lint && pnpm test && pnpm build && ./scripts/check-literals.sh && ./scripts/check-token-copy.sh`; compare A5 with the merge dialog and A11 with their boards at 1440 and 1024 in both themes, and attach the Playwright screenshots at 1440 to the PR.
- [X] T068 [US3] Add "Through the screen" (A5 and A8) to `docs/runbooks/content-merges.md` (B1 writes the rest in T031), and D7 · Lane A to `docs/owner-actions.md`: the screenshots and the WireGuard walk.
- [ ] T069 [US3] After deploy, walk [quickstart A](quickstart.md#lane-a) over WireGuard: a team merge timed from the table (under 1 minute, SC-004) and its A17 entry, a channel merge, and a preset and hidden name in A11, with the hidden name gone from a match in the app within 60 s.

**Status (Claude Code, 2026-11-19):** T057–T066 and T068 are done on `d07-a` in `../madar-a`, cut from the spec commit (`3217548`). B1's T026 wasn't out, so the "Prism mock of the frozen admin document" of T056 didn't exist yet: D7's routes go through `admin/src/api/pendingSchemas.ts` and `pendingClient.ts`, hand-written from [contract admin-api](contracts/admin-api.md) and registered in `http.ts`, and the tests answer them through MSW only, so they don't change when the generated client replaces those two files. T056's `ar.ts` half is in (the five codes in `ErrorCode` and `errorCopy`); its rebase, `pnpm orval` and `responseSchemas` registration wait on T026, then both hand-written files are deleted. `admin/` is green: typecheck, lint (0 errors; the 6 warnings are A4's, older than D7), 444 Vitest tests in 40 files, the build, both copy checks, an unchanged `pnpm orval`, and the 4 Playwright smoke tests.
- **Board over contract, on visuals:** the merge tool is the board's panel beside the table, with the typed «دمج» inside it (step 3), not a separate `ConfirmDialog`; the bulk bar's «دمج» is the contract's, where the board draws a «دمج المحدد» header button. The commit button is the board's primary «دمج ونقل N مباريات».
- **Contract gaps, recorded and not invented:** the survivor card can't show the board's match count and source IDs, because `TeamItem` and `ChannelItem` don't carry them. It shows the logo state and the country (teams) or the frequency (channels).
- **Beyond the tasks:** `/feeds` now reads as a page that doesn't exist (`*` is a not-found state), and `/reports` keeps the V2 placeholder on its own route. A4's preset fixture gains `version`. A2's recent changes read a merge as «دمج».
- **Open:** T056 (after T026), T055 and T067's screenshots for the PR (the local A5 and A11 comparison at 1440 and 1024 in both themes is done), T069 after deploy. **The admin deploys after B1**: A4's presets and A11 need the `version` the D7 API adds.

**Status (Claude Code, 2026-12-11, verify and commit):** every ticked task re-read against its test and the screen contract; all hold. `admin/` is green: typecheck, lint (0 errors, the same 6 A4 warnings), 453 Vitest tests in 41 files, the build and both copy checks.
- **The stand-ins now follow B1's draft `admin.json`** (`../madar-b1`, uncommitted), not only the contract: Orval's names for every function, type and zod schema (`previewTeamMerge`, `commitChannelMerge`, `EnvelopeMergePreview`, `BroadcastPreset`, `SourceHealth`, `listSourcesResponse`, …) and its signatures, with `If-Match` in `options.headers` as every other write sends it. So T056 changes import paths, registers `patchBroadcastPresetResponse` for the `201` create (Orval emits no schema for it), and deletes the two files. Shapes aligned: `MergeMatch.side` and `SourceHealth.retired_at` are required and nullable (every source fixture gains `retired_at: null`), a conflict's `code` is the literal `merge_self_match`, the preview's matches are capped at 200, and a preset delete answers `200` with the null envelope, as the draft says, not the contract's `204`.
- **Fixed:** a preset delete refused with `edit_conflict` sent the stale `version` again on the next confirm (it is now read from the re-read list, like the rename), and one refused with `broadcast_preset_not_found` left the confirmation open. A2 read the server's plural audit entities (`teams`, `channels`) as raw codes, so «… دمج فريق» never showed: both forms read in Arabic now, with A2 and A17 labels for A11's `broadcast_presets` and `hidden_channel_names`. Hidden names are isolated in their own direction (some are Arabic), not forced LTR.
- **Tests added:** the delete after a conflict and after the preset is gone; a preview the server refuses (`merge_not_duplicates`) and a commit refused with `merge_entity_not_found`; the matches list drawing only the rows in view (`WindowedList`); A2 reading the plural entities.
- **For T056:** A2's source tile will carry `retired_at` once the generated `Dashboard` has it. Its tone is already neutral for a retired source, but its label still says «سليم»; give it the retired label then.

**Status (Claude Code, 2026-12-12, phase 2):** T056 and T067 are done on `d07-a`, rebased on B1's merged contract (`6aaa2b5`). `pnpm orval` leaves `admin/src/api/generated/` unchanged; every D7 operation is registered in `http.ts`; `pendingClient.ts` and `pendingSchemas.ts` are deleted. `admin/` is green: typecheck, lint (0 errors, the same 6 A4 warnings), 456 Vitest tests in 41 files, the build, both copy checks and the 4 Playwright smoke tests against Prism. Open: T055 and T069, the owner's walks.
- **Fixed with the switch:** A2's source tile says «متوقف نهائيًا · <date>» for a retired source, which A2's sources figure leaves out. The channel survivor card draws A8's TV mark, not a Latin initial. An odd last count tile spans its row. A11's two boxes share the row height, as the board draws them. `merge_not_duplicates` names the teams' reason (different sports) or the channels' (satellite or kind).
- **T067's screenshots** (A5 and A8 with the merge tool, A11, 1440, both themes) are in [screenshots/lane-a/](screenshots/lane-a/), taken against Prism with the boards' rows given to the tables and lists. Attaching them to the PR is in `docs/owner-actions.md`.
- **Left different from the boards, and why:** «دمج» in the selection bar, not the board's «دمج المحدد» header button (contract); the typed «دمج» in the panel, not a `ConfirmDialog` (board); no match count, source IDs or «مكرر محتمل» on the survivor card or A5's table, and no short code (bS1, ON1) on a logo-less channel or preset, because the lists don't carry them; the preview's count tiles and dated match rows (contract); no drag handle in A11, as presets have no order (R7); at 1024 the table beside the merge tool scrolls sideways. The shell's WireGuard pill and nav badges predate D7.
- **The owner's 2026-12-12 decisions** (`retire-source` audits as `source`; the sync floor) change nothing here: A2 and A17 already name `source` «مصدر».

### Review fixes (round 1)

From [reviews/a-round-1.md](reviews/a-round-1.md).

- [X] A-R1-1 [US3] Make A11's preset rename send the version it was opened from in `admin/src/features/lists/PresetsSection.tsx` and `admin/src/features/lists/PresetForm.tsx`. Today `save` (`PresetsSection.tsx:98-105`) reads `current` from the live presets list when «حفظ» is pressed and uses it both as the `If-Match` version and as the baseline `presetPatch` diffs against, while the form keeps the values it opened with. So after a `409 edit_conflict`, or any re-read of the list while the form is open (deleting another preset does it), the next save sends the other editor's version with a patch that undoes their change (for example their rename), and nothing shows it. After the fix: the version and original values are held from the moment the form opens and are what the save sends and diffs against; on `edit_conflict` the editor sees the current server values through the existing `ConflictDialog` (as `TeamEditor.tsx:225` and `ChannelEditor.tsx` do) and the form is rebased only when the editor chooses to. Replace the test at `admin/src/features/lists/ListsPage.test.tsx:205` ("sends the version it re-read…") with tests that fail before the fix: a save after a conflict never sends a field the editor didn't change, and a list re-read while the form is open doesn't change the `If-Match` the save sends. (HIGH, per constitution VI, contract admin-screens "A11" and product doc §10's conflict dialog)
  - *Done (2026-12-12):* a rename holds the values and the version its form opened with; `edit_conflict` opens `ConflictDialog` with the server's copy («إعادة التحميل» restarts the form from it and its version, «تجاهل تعديلاتي» closes the form, Escape keeps the edits). The test at :205 is replaced by four that failed first: the dialog with no revert on a retry, the reload, the discard, and a list re-read mid-edit keeping `If-Match`. Also fixed, in the same area, A-R1-3: a commit refused with anything but `edit_conflict` or `merge_self_match` reads the teams or channels and matches lists again and clears the typed phrase (`MergeDialog.test.tsx`, `merge_entity_not_found` and a lost answer). The gate is green: `pnpm orval` no diff, typecheck, lint (0 errors), 461 Vitest tests, build, both copy checks, `pnpm e2e` 4/4.

---

## Lane M

**Goal:** a fan searches everything from S14, browses rights in S11, switches sport on S2 when there are other sports, and sees satellite channels offline from a table that syncs by delta.

**Independent test:** with the fake adapter, search «اهلي» and follow a team; open S11 by satellite and by competition to a holder; a football-only day shows no switcher; offline after one sync, S5.2 lists any satellite's channels ([quickstart M](quickstart.md#lane-m)).

### Carried from 006 (M)

- [ ] T070 [US2] (006 T118) Compare S3 live, lineups and S15 with their PNGs in both themes, and hand the owner [006 quickstart M](../006-d06-notifications-and-live-center/quickstart.md#lane-m)'s steps: S3 and every push on an Android phone and an installed iPhone PWA, including a push tapped with the PWA open in a background tab (006 T106's fallback).

### Setup (M)

- [ ] T071 [US2] Until B1's T026 merges, build against a fake adapter shaped like the frozen public document. Then rebase and run `dart run swagger_parser && dart run build_runner build -d && flutter gen-l10n`, and map `sync_reset` and `search_query_invalid` to Arabic copy in ARB.

### Tests first (M, through `RTEST_HOST=flutter-tests rtest` only)

- [ ] T072 [P] [US2] In `app/test/core/db/migration_v4_test.dart`, as `migration_v3_test.dart` does: v3 → v4 creates `Carriages` with the columns of [data-model "Drift"](data-model.md#drift-app-schemaversion-4) and an index on `satelliteId`, and keeps every v3 row.
- [ ] T073 [P] [US2] In `app/test/features/frequencies/channel_sync_test.dart`, against a fake adapter: full sync over two pages; a delta applying upserts then deletes in one transaction and saving the cursor after; `sync_reset` clearing `Carriages` and the cursor and starting over once per launch; a repeated row; an interrupted page leaving the old cursor; at most once per 10 minutes and never two runs at once.
- [ ] T074 [P] [US2] In `app/test/features/search/`, unit tests: grouping in the order فرق · بطولات · قنوات · أقمار · معلقون with empty groups hidden; the highlight index map from `normalizeSearch` back to display characters (tashkeel, tatweel, hamza forms); recent searches (cap 10, dedupe, newest first, remove, clear-all, saved on open or submit only).
- [ ] T075 [P] [US2] In `app/test/features/rights/`: package-count wording (1 «باقة», 2 «باقتان», 3–10 «N باقات», 11+ «N باقة», Western digits); S11 widget tests for the segments, `?by=satellite|competition` in the URL, S11.2 «أقماري» first, S11.3's local search, and S11.4's competitions and carriages with the primary frequency first; each holder row and carriage card has the Arabic screen-reader label of [app-screens](contracts/app-screens.md) (constitution III).
- [ ] T076 [P] [US2] In `app/test/features/search/search_page_test.dart`: field focused on open; nothing sent under 2 characters, 300 ms debounce; `?q=` pre-fills; `Skeleton` on first load; `EmptyState` «لا توجد نتائج لـ «…»» with the query as its own bidi island; `StatusBlock` with retry offline, with recent searches still usable; each tap's route; the follow shortcut for team, competition, channel and commentator, and the «أقماري» toggle for a satellite; a commentator tap opening `CommentatorSheet` with name, photo and upcoming matches; each result row and its shortcut has the Arabic screen-reader label of [app-screens](contracts/app-screens.md) (constitution III).
- [ ] T077 [P] [US2] Widget test that S2 shows no `SportSwitcher` when `meta.sports` has only football, and shows it, football selected, when another sport has `count > 0`; choosing a sport re-reads with `sport=<s>` and window key `<day>|sport=<s>`, and an empty sport shows S2's empty state; each chip reads its sport, count and selected state to a screen reader. Golden tests in `app/test/goldens/sport_switcher_test.dart` and `search_result_row_test.dart`: RTL, both themes, 1.0 and 1.3×.
- [ ] T078 [P] [US2] Widget tests that offline after a sync, S5.2 lists a satellite's carriages from `Carriages` (including a satellite added to «أقماري» offline) with category chips and search, and S6 shows its carriage and same-name rows from `Carriages` with `OfflineBanner` when it has no network document; `StaleHint` past freshness.
- [ ] T079 [P] [US2] In `app/test/features/follows/`, after `PUT /v1/devices/me/follows` the stored set from the response is written back to drift, so a follow on a merged ID shows on the survivor.

### Implementation (M)

- [ ] T080 [US2] In `app/lib/core/db/app_database.dart`, add `Carriages` and bump `schemaVersion` to 4 with `from < 4: createTable(carriages)`; add `channels.sync_cursor`, `channels.synced_at` and `search.recent` to `app/lib/core/settings/app_settings.dart`. T072 passes.
- [ ] T081 [US2] Write `ChannelSync` in `app/lib/features/frequencies/data/channel_sync.dart`, run after the first screen renders on launch and on resume, never blocking S2. T073 passes.
- [ ] T082 [US2] Make `satellite_channels_provider` read `Carriages`, and add S6's offline fallback in `app/lib/features/channel/data/channel_providers.dart`. T078 passes.
- [ ] T083 [US2] Add the highlight index map beside `normalizeSearch` in `app/lib/features/frequencies/domain/search_normalize.dart`, and the recent-search store and grouping in `app/lib/features/search/data/` and `domain/`. T074 passes.
- [ ] T084 [US2] Build S14 in `app/lib/features/search/presentation/`, replacing the `/search` `StubPage` in `app/lib/core/router/app_router.dart`, from `MadarListGroup`, `MadarListRow`, `FollowButton` and `LogoTile`, with Latin names as LTR islands and an Arabic `Semantics` label from ARB on each row and shortcut.
- [ ] T085 [US2] Build `CommentatorSheet` reading `GET /v1/commentators/{id}`, with `MatchRow`s for upcoming matches. T076 passes.
- [ ] T086 [US2] Build S11.1–S11.4 in `app/lib/features/rights/`, replacing the `/rights` stub, with SWR documents `rights:list:<filter>` and `rights:<id>`, `RightsHolderRow` and `FrequencyReadout`, and an Arabic `Semantics` label on each holder row and carriage card; add «حقوق البث» to `app/lib/features/more/presentation/more_page.dart` and make S8's holder rows open `/rights/:id`. T075 passes.
- [ ] T087 [US2] Build `SportSwitcher` once in `app/lib/design/components/sport_switcher.dart` (Chip family, every state in its README, Arabic sport names from PB, no emoji, and a screen-reader label per chip with its sport, count and selected state).
- [ ] T088 [US2] Place it on S2 between the date title row and `FilterChipRow` in `app/lib/features/matches/`, driven by `meta.sports`, with the `|sport=<s>` window key and football the default each launch. T077 passes.
- [ ] T089 [US2] Write the returned follow set back to drift in `app/lib/features/follows/data/`. T079 passes.

### Validation (M)

- [ ] T090 [US2] Run `RTEST_HOST=flutter-tests rtest test/features/search test/features/rights test/features/frequencies test/core/db test/goldens` and the full suite; compare S14, S11.1–S11.4 and S2 with the switcher against their PNGs in both themes at 1.0 and 1.3 text scale, RTL. If the test box is unreachable, say so; no local run.
- [ ] T091 [US2] Add D7 · Lane M to `docs/owner-actions.md` with [quickstart M](quickstart.md#lane-m)'s device steps (S14, S11, S13, offline S5.2 and S6, the second sync's size), and the `app-v*` / `web-v*` tags for the new PWA and Android test build.

---

## Done check

### Carried from 006

006's done check, still open (spec FR-001). Each is the owner's, with the preconditions in [006's done check](../006-d06-notifications-and-live-center/tasks.md#done-check).

- [ ] DC-006 Tick 006's DC1–DC7 there when seen: a goal push with the correct score on Android and an installed iPhone PWA; the live center showing events within 60 s; a frequency change pushing on the test channel; the composer's test send to the saved device only; the audit diff in A17; every type reading correctly on both platforms; each lane's owner items and runbooks in place.

### D7

Copied word for word from delivery-plan Appendix A, row 007:

> A second channel sync downloads < 5 KB; search matches Arabic letter variants; sporteventz and API-Football import; the bridge is retired (or the reason it can't be is logged); S11, S13, S14 on a device

**Preconditions (owner):** B1, B2 and the admin deployed; the new PWA and Android test build out (T091); the `bridge-diff` rows on VPS-2.

- [ ] DC1 A second channel sync downloads < 5 KB, seen in the app's network log on the second launch (SC-001, T033, T091).
- [ ] DC2 Search matches Arabic letter variants: «اهلي», «الأهلى» and «قناه» on a device give the plain form's results (SC-002).
- [ ] DC3 sporteventz and API-Football each have a successful unattended import on the host (SC-009, T040); API-Football only if T034 passed, otherwise its recorded decision.
- [ ] DC4 The bridge is retired with no `legacy` run for 24 h while every other source ran (SC-005, T054), or the reason and the counts are logged in `docs/owner-actions.md`.
- [ ] DC5 S11, S13 and S14 on a real Android phone and an installed iPhone PWA, matching their boards in both themes (SC-007), and S5 and S6 offline after one online launch (SC-008).
- [ ] DC6 Each lane's owner items are in `docs/owner-actions.md`, and every changed operated part has its runbook (FR-070, FR-071).
