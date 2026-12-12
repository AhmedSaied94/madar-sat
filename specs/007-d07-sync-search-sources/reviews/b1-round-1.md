# Implementation review: 007-d07-sync-search-sources, lane B1, round 1

- Date: 2026-12-12 · Reviewer: Claude Code (`/speckit-review-implementation`), Opus 5.5 (`claude-opus-5-5`); layer passes for ops/docs and for security and the API on Sonnet, every finding re-checked here
- Branch: `d07-b1` · Base: `d7fc7bb` (merge base `d7fc7bb`) · Head: `26ef21d`, plus 0 uncommitted files
- Change: 18 commits, 124 files (34 in another lane's folders: the regenerated clients of T026), +14771 −335
- Verdict: **CHANGES REQUESTED** · CRITICAL 0 · HIGH 2 · MEDIUM 7 · LOW 6

B1's own commits: `ff3666a`, `f055552`, `95caab1`, `352da1c`, `c3cb303` (the runbook drafts, on `d07-b1`'s first-parent line), `b9bec0a`, `053e821`, `a0f70e6` and `26ef21d`. The two merges of the spec branch (`9ee0b87`, `b01915c`), and what they bring, are under "Outside this change".

## Checks

| Check | Command | Result |
| --- | --- | --- |
| ruff | `uv run ruff check .` (in `backend/`) | exit 0, all checks passed |
| ruff format | `uv run ruff format --check .` | exit 0, 357 files formatted |
| mypy | `uv run mypy --strict app` | exit 0, 192 source files, no issues |
| pytest | `TEST_DATABASE_URL=postgresql://madar:changeme@localhost:5434/madar TEST_REDIS_URL=redis://:changeme@localhost:6380/0 uv run pytest --cov --cov-report=term-missing -p no:cacheprovider` | exit 0: 3086 passed, 1 skipped (B2's `ast` severity check, skipped until B2's T050). Coverage 95.64 % against the 70 % gate. `merge.py` 99 %, `channel_sync.py` 99 %, `search.py` 100 %, `merged.py` 100 %, `follows.py` 81 % |
| OpenAPI export | `python -m app.cli export-openapi` in a scratch directory with CI's placeholder settings, then `diff` against `backend/openapi/*.json` | exit 0. `public.json` and `admin.json` are identical to the committed ones |
| Breaking changes | `docker run tufin/oasdiff:v1.35.0 breaking <contract-v1 doc> <head doc> --fail-on ERR --err-ignore .github/oasdiff/err-ignore.txt`, for public and admin | exit 0 for both: "No breaking changes to report" |
| Admin client (T026) | `./node_modules/.bin/orval` on a scratch copy of `admin/`, against `backend/openapi/admin.json` | exit 0. `admin.ts`, `admin.schemas.ts`, `admin.zod.ts` and `admin.msw.ts` are byte-identical to the committed files |
| App client (T026), swagger_parser | `flutter pub get --offline && dart run swagger_parser` on a scratch copy of `app/` | exit 0. All 87 generated sources are byte-identical. Two committed files it no longer produces, `models/http_validation_error.dart` and `models/validation_error.dart`, date from D1 and sit outside this change |
| App client (T026), build_runner | `dart run build_runner build -d` | **NOT RUN** (memory). The `.g.dart` and `.freezed.dart` files were read instead: they carry the generator headers, and their field sets match their models |
| Models vs migrations | `alembic upgrade head` on a scratch database, then `alembic.autogenerate.compare_metadata` against `Base.metadata` | exit 0. No table or column differs. The 74 index differences predate D7: the models declare no indexes |
| Alembic up and down on `0010` | `tests/db/test_0010_sync_search_merge.py` (empty database, snapshot fixture, downgrade, D6 statements) | passed, in the pytest run above |
| Forged sync cursor | `channel_sync.sync_page` on a scratch database at head, with `encode_cursor(Cursor(floor=2**70, …))` and with an `after` id of `2**70` | Both raise `sqlalchemy.exc.DBAPIError` ("value out of int64 range"): a `500`, not `400 sync_reset` (B1-R1-7) |
| api-admin command | the `backend.yml` step: `uv run gunicorn --check-config app.admin:app -k uvicorn.workers.UvicornWorker -w 1 -b 0.0.0.0:8001 --forwarded-allow-ips=10.8.0.1` | exit 0 |
| Check bypasses | `git diff d7fc7bb..HEAD -- backend`, searched for skips, `noqa`, `type: ignore`, removed assertions and config changes | All in tests: two `noqa: S608` in `tests/db/test_0010_sync_search_merge.py` (f-string column names taken from a constant table), one `noqa: ARG001` and two `type: ignore`. No new skip or xfail. `test_the_session_database_is_at_head` moved to `test_migrations.py`, where it now expects `0010`. No lint, type or coverage config changed |
| `flutter analyze` / `flutter test`, admin `tsc` / `eslint` / `vitest` / build | — | **NOT RUN**: B1 changes no `app/` or `admin/` source beyond the generated clients, and Flutter and Dart tests never run on this machine |

## Findings

### CRITICAL

None.

### HIGH

#### B1-R1-1: A merge's aliases never reach the importers or the live poller
- Layer: pipelines, api · Source: FR-033 ("turns the duplicates' names into aliases of the survivor"); plan, Complexity Tracking, whose reason is "the duplicate's names become aliases of the survivor, so importers already resolve to it"; constitution II and VII (entity resolution is a test-first area) · Location: `backend/app/services/admin/merge.py:65` (`ALIAS_SOURCE = "manual"`) and `:361-396` (`_add_aliases`). The readers are `backend/app/adapters/resolve.py:40-48`, `:191`, `:217`, `:241-250` and `backend/app/live/links.py:34` · CONFIRMED
- Problem:
  - The merge writes each duplicate's name as one alias, with `source = 'manual'`.
  - Every resolver reads only aliases with the caller's own source (`WHERE source = :source`). No importer, and not the live poller, ever asks for `manual`.
  - The duplicate itself is gone (a team is deleted, a channel soft-deleted), so the exact-name rule no longer finds it either.
  - So after a merge, the duplicate's spelling resolves to nothing for every source that matched it by name. Before the merge, it resolved to the duplicate.
  - `docs/runbooks/content-merges.md:28` tells editors the opposite. The tests check that the alias row exists (`test_merge_teams.py:274`, `test_merge_channels.py:215`), never that a resolver uses it.
- Failure scenario:
  - Team D «الاهلي المصري» is resolved by YallaKora's exact-name rule: it is the one football team with that `name_norm`.
  - An editor merges D into S «الأهلي».
  - On the next YallaKora run, `resolve_team(source='yallakora', name='الاهلي المصري')` finds no `yallakora` alias and no team by that name. The name goes back to `unresolved_names`, and a new match is written without its team id.
  - The live poller's `link_reading` needs both team ids. A filgoal or YallaKora reading with that spelling is never linked to S's next match, so that reader's live score never reaches it.
  - A merged channel's name fails the same way in `resolve_channel`.
- Fix direction:
  - Make the alias work for every resolver. Either the merge writes one alias row per name-resolving source, the per-source convention `unresolved_names` already uses, or `resolve.py` falls back to `manual` aliases after the source's own. `resolve.py` is Lane B2's file, so the second needs B2.
  - Both options change data-model "Merge: what moves" and research R6 step 3, so get the owner's decision first.
  - Then test that after a team merge and after a channel merge, `resolve_team` and `resolve_channel` return the survivor for a name-based source. Correct `content-merges.md:28`.

#### B1-R1-2: An alias mapped in A13 doesn't change `/v1/search`'s cache key
- Layer: api · Source: US1 scenario 9 ("every cached response that shows it changes within 60 s, as the cache key review confirms"), FR-032 (a cached response's key includes "every dataset version it reads"), constitution VI and VIII (an admin edit reaches clients in 60 s or less) · Location: `backend/app/services/admin/unresolved_names.py:35` (`DATASETS = ("unresolved_names",)`) and `:262-273` (`map_name`); `backend/app/api/public/search.py:25`, `:64` · CONFIRMED
- Problem:
  - `/v1/search` reads `team_aliases`, `competition_aliases` and `channel_aliases` (`search.py:151-153`, `:173-179`, `:242-244`).
  - Its `ETag` is computed from `teams`, `competitions`, `channels`, `commentators` and `satellites`, with no time bucket.
  - A13's `map_name` writes the alias, but it bumps only `unresolved_names` (plus `matches` when it filled matches). The search key doesn't change.
  - The merge bumps the right datasets. A13 is the cache review's miss.
- Failure scenario:
  - An editor maps the YallaKora name «الاهلي المصري» to team S in A13.
  - A search for «الاهلي المصري» keeps its old `ETag`. A fresh client gets the stored no-hit response for up to 300 s.
  - An app that revalidates with `If-None-Match` gets `304` until some unrelated edit bumps one of the five datasets, which can take days.
- Fix direction: in `map_name`, also bump the mapped kind's dataset (`teams`, `competitions` or `channels`), so search, and every route that shows the entity, revalidates. Test that mapping a name in A13 changes the search `ETag` and that the mapped name then finds the target. Add the dependency to the cache-review table in `response-cache-and-limits.md`.

### MEDIUM

#### B1-R1-3: A placeholder can be the survivor, which hides real channels
- Layer: api · Source: constitution II; backend/CLAUDE.md (placeholders are hidden from every public channel query) · Location: `backend/app/services/admin/merge.py:118-127` · CONFIRMED
- Problem: `_require_duplicates` checks only `kind` and `satellite_id`. A LiveSoccerTV placeholder (`kind = 'platform'`, no satellite) passes as the survivor for a real platform row. Only the opposite direction is tested (`test_merge_channels.py:322`).
- Failure scenario:
  - In A8, an editor ticks the placeholder first. Lane A's dialog defaults the survivor to the first row selected.
  - The editor merges. The real row's links move to the placeholder, and the real row is soft-deleted.
  - `app/services/common.py:28-35` and the sync hide placeholders, so the channel disappears from match pages and from the apps' tables.
- Fix direction: refuse a placeholder survivor with a listed code, or require the survivor to be published. Test it.

#### B1-R1-4: A joined link keeps the survivor's `source`, so an editor's link can become an importer's
- Layer: pipelines · Source: constitution VII ("they remove only the `match_channels` links they added themselves") · Location: `backend/app/services/admin/merge.py:499-510` and `:513-536`. The removal is at `backend/app/adapters/livesoccertv_links.py:274-278` · CONFIRMED
- Problem: when the survivor and a duplicate are both on a match, the survivor's row is kept with its own `source`, and the duplicate's row is deleted.
- Failure scenario:
  - On match M, S's link came from `livesoccertv`, and an editor added D's (`manual`).
  - After the merge, one row is left, with `source = 'livesoccertv'`.
  - LiveSoccerTV's next listing for M doesn't include the channel, so the importer deletes that row. The link the editor added is gone.
- Fix direction: keep `manual` when either joined link is `manual`, so an importer never inherits a link it didn't add. Test it.

#### B1-R1-5: A duplicate's pending frequency push goes to the survivor's followers, but still describes the duplicate
- Layer: pipelines · Source: constitution II; data-model "Channel" (the `notification_outbox.audience` rewrite) · Location: `backend/app/services/admin/merge.py:611-625`; `backend/app/notifications/dispatcher.py:400-433` and `:502-511` · CONFIRMED
- Problem:
  - The merge rewrites a pending row's `audience.channel_id` to S, but leaves `payload.channel_id` as D.
  - When the 5-minute hold ends, the dispatcher reads D, which is now soft-deleted. It writes a history row on D and builds the push from D's name and tuning.
- Failure scenario:
  - An editor saves a new frequency on D in A8, then merges D into S within 5 minutes.
  - S's followers, who now include D's, are told D's frequency changed to X.
  - The app still shows S's unchanged frequency, because the survivor's fields win.
- Fix direction: at merge time, cancel the duplicates' pending `frequency_changed` rows with a reason, or refuse the merge while one is pending. Test it.

#### B1-R1-6: The sync's paging fields and the other new `meta` keys aren't in the contract
- Layer: api · Source: constitution VI (the exported OpenAPI is the contract; clients are generated, with no hand-written DTOs) · Location: `backend/app/api/public/channels.py:61-63` (`meta` from `SyncMeta.model_dump()`), `backend/app/api/public/matches.py:63-64`, `teams.py:63`. In `backend/openapi/public.json`, every envelope's `meta` is `{"type": "object", "additionalProperties": true}` · CONFIRMED
- Problem:
  - A client pages the sync by `meta.next_cursor` and `meta.more`. Yet `SyncMeta`, `SportCount` and `MergedFromMeta` appear nowhere in the exported document.
  - The generated Dart client exposes `meta` as an untyped map.
  - Before D7, `meta` held only counts and list cursors.
- Failure scenario:
  - A later change renames `more`.
  - `oasdiff` and schemathesis both pass, because the field isn't in the schema.
  - Every installed app stops paging its sync. Lane M has to hand-parse the map today.
- Fix direction: publish a typed `meta` for these routes, for example a meta type parameter on `Envelope`. It is a contract change, so it is the owner's call in the T026 review.

#### B1-R1-7: A forged sync cursor gets `500`, not `400 sync_reset`
- Layer: api · Source: FR-012 and the contract (a cursor that won't decode gets `400 sync_reset`); constitution V (every request validated) · Location: `backend/app/services/channel_sync.py:102-106` (`_count` has no upper bound), bound at `:63-64` and `:175` · CONFIRMED (run, see Checks)
- Problem: a cursor under 200 characters can carry a floor, start or `after` value above `2**63 - 1`. asyncpg refuses to bind it, and the generic handler answers `500 internal_error` and logs a traceback.
- Failure scenario: a client sends a crafted or corrupted cursor such as `{"f": 2**70, …}`. It gets `500`, not the reset its code path handles. Each such request writes an error log.
- Fix direction: cap each value at `2**63 - 1` in `_count`, so it raises `sync_reset`. Bind the id with `literal(…, BigInteger)`. Add the case to `test_a_bad_cursor_is_sync_reset`.

#### B1-R1-8: The merge's concurrency and scale failures surface as `500`
- Layer: db · Source: 4.C (concurrency), plan "Performance Goals" (a merge is "at most a few thousand row updates") · Location: `backend/app/services/admin/merge.py:399-407`, `:513-536` (`_join_link` is one `UPDATE` per shared match, inside `:521-523`), `:587-600`; `backend/app/devices/follows.py:98-106` · PLAUSIBLE
- Problem:
  - Entities are locked in id order. Matches, links and follows are then written in scan order, with no handler for `40P01` (deadlock) or a foreign-key `IntegrityError`.
  - Joined links are updated one statement per match.
  - The `IN` lists of a duplicate's match ids grow with its link history, toward asyncpg's 32,767-parameter limit.
- Failure scenario:
  - A device's `PUT /v1/devices/me/follows` that validated D just before the merge commits then inserts a follow on the deleted team. The result is a foreign-key error and a `500`.
  - Two merges sharing matches, or a merge and an importer touching the same match, can deadlock. One side gets a `500`.
  - Merging two long-lived duplicates of one channel issues thousands of sequential `UPDATE`s inside the lock window.
- Fix direction:
  - Lock the matches `ORDER BY id` before rewriting them.
  - Use set-based `UPDATE … FROM` and `DELETE … USING` for the links.
  - Map `40P01` to a retryable `409`.
  - In `follows.replace`, re-run the survivor mapping on a foreign-key error.

#### B1-R1-9: The rollback runbook promises 404s that the D6 image doesn't give
- Layer: ops · Source: 4.J (every code in a runbook matches the code) · Location: `docs/runbooks/database-migrations.md:151-154` · CONFIRMED
- Problem:
  - The runbook says `/v1/channels/sync`, the merge routes and the preset writes answer `404` after a rollback.
  - On the D6 image, `GET /v1/channels/sync` matches `/{channel_id}` and gets `422 validation_error` (`d7fc7bb:backend/app/api/public/channels.py:21-29`; `IdPath` is an int).
  - `POST …/teams/merge`, `POST …/channels/merge` and `POST /broadcast-presets` match routes that take no POST, so they answer `405`.
  - Only `/v1/search`, `…/merge/preview` and the preset `PATCH` and `DELETE` answer `404`.
- Failure scenario: the owner checks a rollback, sees `422` and `405`, and thinks the rollback failed.
- Fix direction: list the real answers.

### LOW

- **B1-R1-10** `specs/007-d07-sync-search-sources/research.md:30-32` (R2) still says terrestrial rows are excluded, and that a row no longer `kind = 'satellite'` is a delete. The code, the contract and the Lane B1 facts include terrestrial rows. Align R2.
- **B1-R1-11** `backend/app/cli.py:140` prints "its beat slots now skip" on `retire-source`. The skip is Lane B2's T049, which isn't built yet, as `docs/runbooks/imports-and-sources.md:185-186` says. Say instead that manual runs and resumes are refused.
- **B1-R1-12** Runbook details:
  - `content-merges.md:77` and `:99` query `merged_entities` by `old_id` alone. Team and channel ids overlap, so add `entity = 'team'` or `entity = 'channel'`.
  - `response-cache-and-limits.md:133-135` says to raise or lower the search threshold, right above the `.env` limits. It is a code constant (`backend/app/services/search.py:49`), so changing it needs a deploy.
  - `docs/runbooks/README.md:31` and its "After setup" table don't point to imports-and-sources "Retire or unretire a source".
  - `database-migrations.md:136-138` names only the `channels` lock. The same transaction also rewrites `satellites` and builds three GIN indexes.
- **B1-R1-13** `backend/CLAUDE.md` lacks two rules this change relies on:
  - Every writer of a synced column must bump `channels`, or devices get `304` for good. The rule is only in `response-cache-and-limits.md:84-87`.
  - Every new public route id needs a `cache.TTL_S` entry.

  It also describes only the 32-hex entity version, but the merge's `If-Match` is `"m1;<id>:<16 hex>;…"`.
- **B1-R1-14** Input edge cases that answer `500` or skip a check:
  - `merge.py:150-152`: `"²".isdigit()` is true but `int("²")` raises, so an editor's `If-Match: "m1;²:x"` gets `500` instead of `409`.
  - `search.py:275`: `by_norm[norm]` raises `KeyError` if a matched channel is hidden or deleted between the two statements.
  - `search.py:99-100`: the cache key normalizes a raw `q` over 256 characters before the handler refuses it, so a padded `q` can get a cached `200` instead of `422`.
  - `channel_sync.py:206-208` echoes the raw cursor, so junk-padded variants of one cursor are separate cache entries.
- **B1-R1-15** `backend/app/devices/follows.py:81-96` maps merged ids before checking them. If a channel survivor is later soft-deleted, `unknown_follow_target` names the survivor's id, which the app doesn't hold, so the app can't drop it, and every later `PUT` fails. Report the ids that were sent.

## Requirements

| Requirement | Built in | Proven by | Status |
| --- | --- | --- | --- |
| US1 scenario 1: full sync in pages, the last cursor "up to date" | `app/services/channel_sync.py:163-210`, `app/api/public/channels.py:45-63` | `tests/api/test_channels_sync.py:123`, `:162` | Built |
| US1 scenario 2: a delta with only the edited carriage and the deleted IDs | `channel_sync.py:173-200` | `test_channels_sync.py:221`, `:235`, `:248`, `:261` | Built |
| US1 scenario 3: nothing new, the same cursor or `304` | `channel_sync.py:206-208`, the ETag in `app/api/deps.py` | `test_channels_sync.py:332` | Built |
| US1 scenario 4: a bad or old cursor gets `400 sync_reset` | `channel_sync.py:109-128`, `app/api/errors.py` | `test_channels_sync.py:420`, `:427`, `:437` | Built (a forged oversized cursor gets `500`: B1-R1-7) |
| US1 scenario 5: Arabic letter variants give the same results | `app/services/search.py:68-75`, the SQL `ar_normalize` | `test_search.py:192`, `:202`, `:227`, `tests/unit/test_arabic.py` | Built |
| US1 scenario 6: five groups, best first, capped, `types` | `search.py:112-134`, `:297-308`, `app/api/public/search.py` | `test_search.py:289`, `:303`, `:321`, `:345` | Built |
| US1 scenario 7: a one-letter typo in a name of 5+ letters | `search.py:49` (0.5) | `test_search.py:232`, `:241`, `:255` | Built |
| US1 scenario 8: rights holders by satellite, by competition, or all | `app/services/catalog.py` `_holder_extras` | `tests/api/test_rights_holders.py` | Built |
| US1 scenario 9: an admin edit changes every cached response within 60 s | `app/api/cache.py`, the `ETag(...)` datasets | `tests/api/test_cache.py` (including both merges) | **Partly**: an alias mapped in A13 doesn't reach search (B1-R1-2) |
| FR-010–FR-014 sync | `channel_sync.py`, the `0010` trigger | `test_channels_sync.py` (including the two real-commit floor tests), `tests/db/test_0010_sync_search_merge.py` | Built (`meta` untyped: B1-R1-6) |
| FR-020–FR-024 search | `search.py`, `api/public/search.py` | `test_search.py` (34 tests) | Built |
| FR-030 rights holders | `catalog.py` | `test_rights_holders.py` | Built |
| FR-031 `meta.sports` | `app/services/matches.py` `sport_counts` | `tests/api/test_other_sports.py` | Built |
| FR-032 cache review | `cache.py`, `api/public/{commentators,competitions,channels}.py`, the runbook table | `test_cache.py` | **Partly**: alias writes are missed (B1-R1-2) |
| FR-033 merges | `app/services/admin/merge.py`, `api/admin/_merge.py` | `tests/admin/test_merge_teams.py`, `test_merge_channels.py` | **Partly**: the aliases have no effect (B1-R1-1) |
| FR-034 refusals and roles | `merge.py:95-170`, the routers' `require_editor` | the merge tests (`test_merge_teams.py:391-500`), `test_admin_routes_have_roles.py` | Built (a placeholder survivor is allowed: B1-R1-3) |
| FR-035 merged IDs on public reads and follows | `app/services/merged.py`, `services/teams.py`, `services/channels.py`, `devices/follows.py` | `test_discovery_details.py`, `tests/devices/test_follows.py` | Built |
| FR-036 presets | `services/admin/lists.py`, `api/admin/lists.py` | `tests/admin/test_broadcast_presets.py` | Built |
| FR-038 and R8, B1's part: `retired_at`, `source_retired`, `retire-source` | `services/admin/sources.py`, `cli.py` | `tests/admin/test_sources.py`, `tests/auth/test_cli_sources.py` | Built |
| FR-040, B1's callers pass a severity | `app/live/*.py`, `notifications/dispatcher.py`, `cli.py` | `tests/live/test_problems.py`, `test_tasks.py`, `test_capture.py`, `tests/notifications/test_dispatcher.py` | Built |
| SC-001 sizes | `channel_sync.py` | `test_channels_sync.py:363` (sizes on the fixture) | Built. The host measurement is T033 (open until after the deploy) |
| SC-002 50 names | `search.py` | `test_search.py:202` (over 500 variants) | Built |
| SC-003 search p95 | — | T033 (open until after the deploy) | Not yet (host) |
| SC-004, B1's part: nothing points at a deleted ID | `merge.py` | `test_merge_teams.py:199` | Built |

## Task audit

Ticked 28 (T005–T032), verified 28, not done 0, partly done 0. T003 and T004 (owner-gated, carried from D6) and T033 (after the deploy) are open, as they should be.

| Task | Note |
| --- | --- |
| T022 | Does what it says, per data-model, but the aliases it writes have no effect (B1-R1-1) |
| T026 | No PR: the orchestrator merged the contract into the spec branch (`6aaa2b5`), as the Lane B1 facts record. The clients are verified as unedited generator output (see Checks) |
| T027, T029 | The cache review missed the alias writes in A13 (B1-R1-2) |
| T030 | Built against B2's T045 as merged into the spec branch, not on `master` as the task said. The code is the same; this follows the orchestrator's merge order |
| T031 | `content-merges.md:28` presents the alias as working (B1-R1-1), and the rollback answers are wrong (B1-R1-9) |

## Owner must review

- `backend/alembic/versions/0010_sync_search_merge.py`. It is expand-only, and the D6 statements run against it (tested). Check:
  - the backfill, which runs with `channels_set_updated_at` disabled for one statement;
  - the trigger's list of served columns, which decides what a sync resends;
  - the single transaction. It holds `channels` and `satellites` (a generated-column rewrite) and builds three GIN indexes, with no `lock_timeout`.
- `backend/openapi/public.json` and `backend/openapi/admin.json`. The changes are additive and `oasdiff` is clean. Look at:
  - the untyped `meta` (B1-R1-6);
  - the merge `ETag` format `"m1;<id>:<16 hex>;…"`, which A5 and A8 send back;
  - `352da1c`'s edits to `contracts/admin-api.md` and `public-api.md`, which align the contract with the code: the preview refusals, `validation_error`, preset `DELETE` answering 200, terrestrial rows in the sync, and the 256-character raw `q` limit.
- `backend/app/services/admin/merge.py`: the one write path that rewrites matches, links, follows and pending pushes in one transaction. Look at:
  - the outbox audience rewrite at `:611-625`, a change to who receives a push (B1-R1-5);
  - the aliases (B1-R1-1);
  - the placeholder survivor (B1-R1-3);
  - the link `source` (B1-R1-4).
- `backend/app/api/admin/_merge.py`, `api/admin/lists.py` and `api/admin/sources.py`: the new admin write routes. Their roles come from each router's `require_editor`, and the roles test walks every route.
- `backend/app/devices/follows.py`: maps merged IDs before storing them, under the device row lock.
- `backend/app/services/admin/unresolved_names.py` `map_name`: the bump B1-R1-2 asks for.
- `set_retired` in `backend/app/services/admin/sources.py` and `retire-source` in `backend/app/cli.py`: a system audit row with `entity = 'source'`, as decided. Both actor columns are NULL, and an unknown source name is refused.
- UI screens: none in this lane.

## Outside this change

- Brought in by the merges of the spec branch (`9ee0b87`, `b01915c`), not B1's code: the status-file section of the root `CLAUDE.md`, `docs/status.md`, `contracts/bridge-and-alerts.md`, R1's floor wording in `research.md`, and the wording of T014 and T019 in `tasks.md` (commits `fe9129e`, `512e591`, `78f0dfd`, `3e03afb`, `c330864`, `4eb623f`). The owner's two decisions there (the `source` audit entity, and the floor taken at a pass's first page) match the code, the tests and the runbooks.
- `app/lib/core/network/generated/models/http_validation_error.dart` and `validation_error.dart` date from D1. Today's swagger_parser no longer produces them, and nothing exports them. Remove them in a client regeneration that deletes stale files.
- Four anchors in `docs/owner-actions.md` predate D7 and don't resolve: `../delivery-plan.md`, `firebase-hosting.md#the-hashed-release-layout`, `live-poller.md#a-held-final-score` and `uptime-kuma.md#4-push-monitors-six`.
- `imports-and-sources.md:185` and `on-call.md:55-58` carry caveats that go stale once B2's T049 and B1's T030 are deployed. They belong to B2's T051.

## Not reviewed

- `build_runner`'s Dart output (`.g.dart`, `.freezed.dart`) was read, not regenerated (memory).
- The Flutter and admin suites: no source of theirs changed in this lane, and Flutter and Dart tests never run on this machine.
- SC-001 and SC-003 on the host (T033), and the deploy of `0010`: these are the owner's, after the merge.
- Lane B2's `app/adapters/` code. It was read only where B1's merge and sync depend on it (`resolve.py`, `livesoccertv_links.py`, `alerts.Severity`).
