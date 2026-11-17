# Implementation Plan: D7 · Sync, search and sources

**Branch**: `007-d07-sync-search-sources` (lanes: `d07-b1`, `d07-b2`, `d07-a`, `d07-m`) | **Date**: 2026-11-10 | **Spec**: [spec.md](spec.md)

**Input**: Feature specification from `specs/007-d07-sync-search-sources/spec.md`

## Summary

The app's channel list moves into drift and updates by delta, one search covers five kinds of entity, editors can merge duplicates, and the Firestore bridge gets the evidence it needs to be retired.

- **B1:**
  - `GET /v1/channels/sync`, keyed on a new `channels.sync_xid` with a snapshot-`xmin` floor, so a long import can't hide a change.
  - `GET /v1/search`, using the existing `name_norm` trigram indexes plus aliases.
  - `meta.sports` on `/v1/matches`, and three fields on rights holders.
  - Team and channel merge (preview + commit), and broadcaster preset writes.
  - The cache review, which fixes one route that never cached.
- **B2:**
  - A daily bridge diff stored per day, and a `retired` source state.
  - Severities on every alert: critical with sound, warning silent, info in a morning digest.
- **A:** the merge dialog on A5 and A8, A11 lists, and A13's retired card. A12 is dropped (O8).
- **M:** S14 search, S11 rights, the `SportSwitcher` on S2, and a drift `Carriages` table read by S5.2 and S6 offline.

Evidence and choices are in [research.md](research.md), storage in [data-model.md](data-model.md), and the rules each lane builds against in [contracts/](contracts/).

## Technical Context

**Language/Version**: Python 3.13 (backend), Dart with Flutter stable 3.47.7 (app), TypeScript strict with React 18 (admin).

**Primary Dependencies**: None added. `pg_trgm` (since `0002`), Riverpod, go_router, drift, React Query, RHF + Zod, Orval and swagger_parser are already in place.

**Storage**:
- PostgreSQL 16: one expand-only revision `0010` ([data-model.md](data-model.md)), with `channels.sync_xid`, `satellites.name_norm`, alias trigram indexes, `merged_entities`, `sources.retired_at` and `bridge_diff_reports`.
- Redis 7: the alert digest list.
- Drift `schemaVersion` 4: the `Carriages` table. New `app_settings` keys for the cursor and recent searches.

**Testing**:
- Backend: pytest on PostgreSQL 16, contract tests (schemathesis) on both documents, and the migration up/down.
- Admin: Vitest with MSW, plus Playwright screenshots.
- App: unit, widget, migration and golden tests through `RTEST_HOST=flutter-tests rtest` only.
- A test comes first in every task.

**Target Platform**: VPS-1 (API, Postgres, Redis), VPS-2 (workers, beat), Android closed test, the installed iPhone PWA, the admin on WireGuard.

**Project Type**: The D1 monorepo: API, workers, mobile and PWA client, admin SPA.

**Performance Goals**:
- A second sync after one change is < 5 KB, and an empty one < 1 KB (SC-001).
- The first full sync is about 45 KB gzipped, after the first screen.
- Search p95 < 150 ms cached, < 400 ms uncached (SC-003).
- A merge commits in one transaction of at most a few thousand row updates (largest team: about 200 matches).

**Constraints**:
- $0/month.
- `/v1` is additive only, with `oasdiff` clean, so builds in the field keep working: no sport still means football, and old team/channel IDs still answer.
- No new polling: the sync runs on launch and on resume.
- Recent searches stay on the device.

**Scale/Scope**:
- Data: 949 satellite carriages, 1,513 teams, 134 competitions, 119 commentators, 32 satellites, 75 rights holders.
- Work: 4 lanes, 2 new public endpoints, 4 merge and 3 preset admin routes, 1 revision, 1 drift migration, 2 beat tasks.

No unknowns remain open in the design. Three small facts are checked in B1's first task, and each has a recorded fallback:
- whether `terrestrial` rows belong in S5.2 ([R2](research.md#r2-what-a-sync-row-carries-and-what-counts-as-deleted));
- whether `match_custom_broadcasts` references presets ([R7](research.md#r7-lists-for-a11));
- the `word_similarity` threshold, tuned by the 50-name test ([R3](research.md#r3-search)).

## Constitution Check

*Checked before research and again after design, against constitution 1.4.0.*

| Principle | Check | Result |
|---|---|---|
| I. The Answer First | S14 and S11 add paths to the answer and remove none. S6 still opens in one tap from a search result. Carriage rows in S5.2 keep the readout collapsed and «أقماري» first, now read from drift. The sport switcher is hidden on football-only days, so S2 doesn't change for most users. Banner rule: no banner while search is open | Pass |
| II. Honest Data | Offline S5.2 and S6 show `StaleHint` / `OfflineBanner` past their freshness. A merged ID answers with the survivor and says so (`meta.merged_from`), and nothing is guessed. The diff report states what's missing and lists explained gaps apart. Search doesn't invent matches: below the threshold it shows the empty state | Pass |
| III. Arabic-Native, RTL | Latin channel and satellite names in search rows and S11 are LTR islands. The query in the empty state is its own island. Package counts use the Arabic dual and plural with Western digits. Frequencies use `FrequencyReadout`. New copy goes in ARB and `ar.ts`. Every new `error.code` is mapped | Pass |
| IV. Tokens and Components | `SportSwitcher` is built once under its `INDEX.md` name, with a golden. Search rows reuse `MadarListRow`, `FollowButton` and `LogoTile`. Holder rows reuse `RightsHolderRow`. The admin reuses `DataTable` selection and `ConfirmDialog`. Each screen is checked against its PNG | Pass |
| V. Trust on the Server | Merge and preset routes are only on `app.admin:app`, with `require_editor`. Every body is a Pydantic model with caps: ≤ 10 duplicates, `Name120`, and `q` ≤ 64. Search is bound SQL with the user's text as a parameter only. Search and sync are rate-limited like every `/v1` router. Recent searches never leave the device. The bridge key comes off the host at retirement | Pass |
| VI. Contract-First | All `/v1` changes are additive, and both clients are regenerated. Sync and search have `ETag`s from dataset versions. Merges and preset writes need `If-Match`, write audit and bump datasets last. The merge doesn't lock the moved matches' team fields | **One exception, in [Complexity Tracking](#complexity-tracking)** |
| VII. Pipelines | `bridge-diff` and `alert-digest` use `bind=True`, the base retry and a Redis lock. The diff's daily row is an upsert, so re-runs are safe. A retired source is skipped before any fetch. Alert delivery never fails a task. Merges insert no outbox row | Pass |
| VIII. Lean Clients | The channel table is drift, stale-while-revalidate, with the cursor in `app_settings` and no SharedPreferences. The sync runs after first render and only on launch or resume. S5.2's lists are virtualized as now. Riverpod providers hold the logic | Pass |
| IX. Zero Cost | No new service or container. Kuma's second notification is the same bot | Pass |
| Quality gates | Tests first in every task. Runbooks and owner-actions in the same change. An expand-only revision with a tested downgrade | Pass |

**After design.** The design added nothing the check above doesn't cover. Re-checking found and fixed three points:
- **Follows on merged IDs.** The first draft returned the survivor on public reads but would have lost a device's follow on its next `PUT`. The `PUT` now maps merged IDs and returns the stored set (R6).
- **Cursor on `updated_at`.** That cursor could skip a long import's rows, so it moved to `xid8` (R1).
- **Recoveries.** FR-040 said recoveries post at once, which contradicted the owner's answer. It was corrected so recoveries go to the digest.

## Project Structure

### Documentation (this feature)

```text
specs/007-d07-sync-search-sources/
├── spec.md
├── plan.md
├── research.md
├── data-model.md
├── quickstart.md
├── contracts/
│   ├── public-api.md          # sync, search, rights, sports, merged IDs, cache fixes
│   ├── admin-api.md           # merges, presets, retired sources, error codes
│   ├── bridge-and-alerts.md   # severities, digest, diff, retirement
│   ├── app-screens.md         # S14, S11, S13, channel table
│   └── admin-screens.md       # merge dialog, A11, A13 retired, A12 dropped
├── checklists/requirements.md
└── tasks.md                   # /speckit-tasks
```

### Source Code

```text
backend/                                        # Lane B1, except adapters
├── alembic/versions/0010_sync_search_merge.py
├── app/services/channel_sync.py, search.py      # new
├── app/services/catalog.py, matches.py, teams.py, channels.py   # rights fields, meta.sports, merged IDs
├── app/services/admin/merge.py                  # new: preview, commit, moves
├── app/services/admin/lists.py, sources.py      # presets writes, retired
├── app/api/public/channels.py, search.py (new), matches.py, teams.py, commentators.py
├── app/api/admin/teams.py, channels.py, lists.py, sources.py
├── app/api/cache.py, errors.py
├── app/devices/                                 # follows mapping
├── app/live/*.py, app/notifications/dispatcher.py   # severities on their alerts
├── app/cli.py                                   # retire-source, unretire-source
├── app/schemas/public.py, admin.py
├── openapi/                                     # exported
└── tests/public/, tests/admin/, tests/contract/

backend/app/adapters/                           # Lane B2
├── alerts.py                                    # Severity, digest
├── bridge_diff.py                               # new: the day's diff (pure rules + query)
├── report.py                                    # diff subcommand
├── tasks.py, schedule.py                        # ops.bridge_diff, ops.alert_digest, retired skip
├── health.py                                    # severities, fixtures_down
backend/tests/adapters/

admin/src/                                      # Lane A
├── features/merge/                              # new: MergeDialog
├── features/teams/TeamsPage.tsx, features/channels/ChannelsPage.tsx
├── features/lists/                              # new: A11
├── features/sources/                            # retired card
├── features/shell/navigation.ts, app/App.tsx    # /lists, feeds entry removed
├── api/generated/ (Orval, unedited), api/http.ts, i18n/ar.ts

app/lib/                                        # Lane M
├── core/db/app_database.dart                    # v4, Carriages
├── core/network/generated/                      # generated, unedited
├── core/settings/app_settings.dart              # new keys
├── design/components/sport_switcher.dart        # new
├── features/search/                             # new: S14, CommentatorSheet
├── features/rights/                             # new: S11
├── features/frequencies/data/channel_sync.dart  # new; satellite_channels_provider reads drift
├── features/channel/data/channel_providers.dart # offline fallback
├── features/matches/                            # switcher, sport window key
├── features/more/presentation/more_page.dart, features/competition/  # entry points
├── features/follows/data/                       # write back the stored set
app/test/

docs/runbooks/{response-cache-and-limits,imports-and-sources,source-alerts,uptime-kuma,on-call,secrets,README}.md
docs/{system-design,product-business,delivery-plan,owner-actions}.md
```

Exact file names inside `features/` follow what each lane finds when it starts.

**Structure decision:**
- The merge is one service module with one transaction per entity type, beside `writer.py`, not a generic framework.
- The diff's rules are a pure function over rows, so they can be tested without Celery.
- `alerts.py` stays B2's, and each lane changes its own call sites.

## Order of work

1. **Docs reach the lanes:**
   - PB §10 A12 and §9 S12 record O8;
   - SD §6.5 notes merges are an editor action;
   - SD §6.3.2's sync row says satellite carriages;
   - the delivery plan's D8 row drops S12.

   This is FR-053 and FR-071. The spec's commit carries it.
2. **B1's contract PR merges first:** `0010`, schemas, both OpenAPI documents, and handlers that validate and persist (sync, search, merge preview returning real data, presets). Both clients regenerate here. A and M build from this, and B2 rebases on it for `retired_at` and `bridge_diff_reports`.
3. **In parallel:**
   - **B1:** sync and its cursor tests first, then search with the 50-name test, merges with every collision case, presets, the cache review, and the severities on its alert callers.
   - **B2:** `Severity` and the digest (default `WARNING`), then the diff and its beat entry, then the retired skip. The diff must deploy on day one, because the 3 clean days start counting from it.
   - **A:** `MergeDialog` against the mock, then A11, then A13's card.
   - **M:** drift v4 and `ChannelSync`, then S14, S11, then `SportSwitcher`.
4. **Last B2 task:** the `ast` test requiring `severity` at every call site, once B1's alert PR has landed.
5. **Deploy:** B1, then B2 (beat restart for the two entries), then the admin, then the PWA and Android build.
6. **The owner** reads the diffs and retires the bridge when 3 days are clean, or logs why not. Then the done check.

### What crosses lanes

| Needs | From | Interface |
|---|---|---|
| B2's diff table, retired column | B1 | `0010` |
| B1's alert calls pass `severity` | B2 | [`send_alert`](contracts/bridge-and-alerts.md#alert-api-backendappadaptersalertspy-b2) |
| B2's retire CLI | B1 | `app/cli.py retire-source` |
| A's merge, presets and retired card | B1 | Generated client; Prism mock until it lands |
| M's sync, search, rights and sports | B1 | Generated client; fake adapter until it lands |
| M writes back the follow set | B1 | `PUT /v1/devices/me/follows` response |

## Runbooks and owner actions

| Runbook | Change |
|---|---|
| `response-cache-and-limits.md` | The route-by-route cache table (R10), sync and search limits, `sync_reset` |
| `imports-and-sources.md` | The diff report, reading it, retiring and unretiring a source, the bridge's rows after retirement |
| `source-alerts.md` | Severities, the digest and its time, the fallback, how to send a test alert of each severity |
| `uptime-kuma.md` | The second notification and which monitors use it, and the known limit on "up" messages |
| `on-call.md` | The alert table with severities; the "To the bridge" fallback row once retired |
| `secrets.md` | Removing `SATAIR_FIREBASE_*` at retirement, and how to put them back |
| A content runbook, `content-merges.md` (new) | Merging teams and channels: when, what moves, what can't be undone, and finding a merge in A17 |
| `README.md` | Setup order and the "After setup" table |

`docs/owner-actions.md` gains D7's section per lane when each lane finishes. Known owner items:
- read three diff reports and approve the retirement, or log why not;
- run `retire-source` and remove the key;
- set up Kuma's second notification;
- check each severity in the chat and the next digest;
- walk S11, S13 and S14 on Android and an installed iPhone PWA;
- the done check.

O8 is marked decided (done 2026-11-10).

## Risks

| Risk | What we do |
|---|---|
| A merge is wrong and can't be undone in the UI | Preview with counts and matches, the typed «دمج», audit with every ID. Recovery is manual from `merged_entities` and the audit diff, described in `content-merges.md` |
| A long-running sync page on 1 OCPU | 500-row pages on an index, cached per cursor for 300 s. Most clients send the same up-to-date cursor |
| Search's similarity threshold finds too much or too little | A named constant, tuned by the 50-name test. Exact and prefix matches always come first |
| The diff is never clean because LiveSoccerTV covers fewer channels than Sat Air's hand-entered lists | The report shows which matches and channels, and the owner decides. The done check accepts a logged reason, and the follow-up retires the bridge later |
| The bridge is retired and an importer then fails | `unretire-source` plus the two settings bring it back with no deploy, as in the runbook |
| A device keeps an old team ID in drift and loses the follow | `PUT` maps merged IDs, and the app writes the stored set back |
| The first full sync on a slow 3G line | It runs after the first screen and in the background. S5.2 keeps its network document until the table is first filled |
| Kuma's "up" messages don't go to the digest | Accepted and documented. They follow their notification's sound setting |
| Moving `alerts.py`'s signature breaks callers mid-day | A default of `WARNING`, removed by the `ast` test only after B1's callers pass severities |

## Complexity Tracking

| Exception | Why needed | Simpler alternative rejected because |
|---|---|---|
| **VI:** a team or channel merge rewrites `matches.home_team_id` / `away_team_id` and `match_channels` without adding those fields to the matches' `locked_fields` | The merge is a reference fix, not a content edit on the match. The duplicate's names become aliases of the survivor, so importers already resolve to it. It still requires `If-Match` (the preview's), writes audit and bumps datasets | Locking would freeze the team fields of every match the merge touched, about 200 for a large club, so importers could never correct them, and the editor would have to unlock each one by hand |
