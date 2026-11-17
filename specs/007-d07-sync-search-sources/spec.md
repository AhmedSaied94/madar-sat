# Feature Specification: D7 · Sync, search and sources

**Feature Branch**: `007-d07-sync-search-sources` (lane branches `d07-b1`, `d07-b2`, `d07-a`, `d07-m`)

**Created**: 2026-11-10

**Status**: Draft

**Input**: User description: "lets start d07". Scope is the brief "D7 · 007-d07-sync-search-sources" in `docs/delivery-plan.md` Appendix B. The done check is catalog row 007 in Appendix A: a second channel sync downloads < 5 KB; search matches Arabic letter variants; sporteventz and API-Football import; the bridge is retired (or the reason it can't be is logged); S11, S13, S14 on a device.

| | |
| --- | --- |
| Goal | The offline channel cache syncs by delta, search works across everything, and the old Firestore bridge is gone |
| Phase | V1 (delivery-plan §6) |
| Starts from | 006, merged to `master` as #50. Its unchecked tasks come first (FR-001) |
| Contract | One expand-only revision if one is needed; the next free number is `0010`. Public: `GET /v1/channels/sync`, `GET /v1/search`, `GET /v1/rights-holders` list filters (the detail exists since D5), the `sport` filter on `/v1/matches` used by a client for the first time. Admin: team and channel merge (preview + commit), lists (broadcaster presets, hidden channel names). No feeds CRUD: O8 drops Feeds from the app |
| Flags | None new |
| Implements | SD §6.2.4, §6.3.2 (sync, search, rights holders), §6.4 (merge, lists), §7.4, §10 step 5 · PB §9 S11, S13, S14 · PB §10 A5 merge, A8 merge, A11 · O8 decided |

Shorthand: **SD** = `docs/system-design.md`, **PB** = `docs/product-business.md`, **app:** / **admin:** = a board in `madar-design/app-flutter/SCREENS.md` / `madar-design/admin-react/SCREENS.md`.

## Clarifications

### Session 2026-11-10

- Q: O8 is due today. Keep Feeds (A12 now, S12 on D8), or drop them from the app? → A: Drop them from the app and keep the table (the default). No A12 and no S12 (FR-036, FR-053).
- Q: Who gets which alert? → A: One chat, the owner's existing Telegram chat. Critical alerts with sound (live poller stopped, all sources down, backup failed, pushes failing), warnings silently (one source failing, zero items, stuck match), info in one daily digest (recoveries, the daily diff report) (FR-040).
- Q: Should the phone's offline channel table hold every channel row, or only some? → A: Satellite carriages only (949 in the snapshot), on every satellite. Broadcaster and platform rows with no satellite stay online-only, through match detail (FR-010, FR-063).
- Q: Who may merge duplicate teams or channels? → A: Any editor, and admins. The preview, typed confirmation, stale check and audit entry are the guard; SD §6.5's admin-only "destructive bulk actions" doesn't cover merges (FR-034).
- Q: If the bridge has never run on the host, does D7 start its shadow run and retire it later, or only log the reason? → A: Start the shadow run on the first deploy. D7 closes with the reason logged, and the bridge is retired in a follow-up task once 3 clean days pass and the owner approves, even after D7 merges (FR-038).
- Q: In S14, what do commentator and satellite rows do before S17 exists? → A: A commentator row has the follow shortcut, and a tap opens a small sheet with their upcoming matches (not the full S17). A satellite row's shortcut adds it to or removes it from «أقماري», and a tap opens S5.2 (FR-024, FR-060).

## User Scenarios & Testing *(mandatory)*

The four stories are the four lanes of the day (delivery-plan §4). Each lane can be built and tested on its own against the agreed contract.

### User Story 1 - Lane B1: the app stays light, channels update by delta and search finds names however they're spelled (Priority: P1)

A fan opens the app on a slow mobile connection. The channel list on the phone is already there from last time, and only what changed since then comes down. When they type «الاهلي» or «الأهلى», they find الأهلي; typing «قناه» finds «قناة».

**Why this priority**: Two of the done check's five items (the < 5 KB second sync and Arabic-variant search) are this lane's, and Lane M's S14 and offline cache read what it serves.

**Independent Test**: Against a snapshot load, run a full sync, then change one carriage's frequency and delete another through the admin API, and sync again from the returned cursor: the second response holds one upsert and one deleted ID and is under 5 KB compressed. Search for each normalization pair and see the same result set.

**Acceptance Scenarios**:

1. **Given** no cursor, **When** a client asks for the channel sync, **Then** it gets every live satellite carriage (on all satellites) in pages, each page with a next cursor, and the last page's cursor marks "up to date".
2. **Given** a cursor from an earlier sync and one carriage edited since, **When** the client syncs from it, **Then** it gets only that carriage, plus the IDs of carriages deleted (soft or hard) since the cursor, and a new cursor.
3. **Given** nothing changed since the cursor, **When** the client syncs, **Then** the response is empty with the same cursor, or a `304` with its ETag.
4. **Given** a cursor the server can't answer from (it won't decode, or it was issued for an older sync format), **When** the client syncs, **Then** the response tells it to reset and start a full sync, with a stable error code.
5. **Given** names spelled with أ/إ/آ/ٱ, ى/ئ, ؤ, ة, tashkeel or tatweel, **When** a fan searches with any variant, **Then** the results are the same as for the plain form.
6. **Given** a query of 2 or more characters, **When** a fan searches, **Then** they get teams, competitions, channels, commentators and satellites, grouped by type, best match first, each group capped, and limited to the requested `types` when given.
7. **Given** a query with a typo of one letter in a name of 5 or more letters, **Then** the intended name is still among the results.
8. **Given** a fan asks for rights holders on a satellite or for a competition, **Then** they get those holders with logo, name, competitions and package count; with neither filter, all holders.
9. **Given** an admin edit to any public dataset, **Then** every cached response that shows it changes within 60 s (SD §11), as the cache key review confirms.

---

### User Story 2 - Lane M: a fan searches everything, browses rights and switches sports (Priority: P2)

A fan taps search on S2, sees their last searches, types a name and gets results grouped as فرق · بطولات · قنوات · أقمار · معلقون, with the matched text highlighted and a follow button on each row. From More they open حقوق البث and browse rights by satellite or by competition. When there are other-sport matches today, a sport switcher appears on S2.

**Why this priority**: The done check needs S11, S13 and S14 on a device, and the channel cache must start syncing by delta so the second sync stays small.

**Independent Test**: With a mock or the deployed API, search «اهلي» and follow a team from the results; open S11 by satellite and by competition and reach a holder; switch to another sport on S2 and back. Airplane mode: S5 and S6 still show channels from the synced table.

**Acceptance Scenarios**:

1. **Given** S14 opened, **Then** the field is focused and the recent searches show, newest first, each removable, with a clear-all.
2. **Given** results, **Then** they're grouped in the order of PB S14 with the matched part highlighted. Tapping a team, competition or channel opens S7, S8 or S6; a satellite opens S5.2; a commentator opens a small sheet with their upcoming matches. The shortcut follows or unfollows a team, competition, channel or commentator, and adds a satellite to or removes it from «أقماري», without leaving the screen.
3. **Given** no results, **Then** S14 shows «لا توجد نتائج لـ «…»» with the query.
4. **Given** S11.1, **Then** it has the two segments «حسب القمر» / «حسب البطولة»; S11.2 lists satellites, then holders on the one chosen; S11.3 has a searchable competition list, then holders for it; S11.4 shows the holder's competitions and its carriages per satellite with the primary frequency first.
5. **Given** today's window holds football only, **Then** S2 shows no sport switcher. **Given** another sport has matches, **Then** the switcher appears, football stays the default, and the choice filters S2 (S13).
6. **Given** a first launch, **Then** the app downloads the full channel sync into its local table; **given** a later launch, **Then** it syncs from its saved cursor; **given** a reset answer, **Then** it starts over and replaces the table.

---

### User Story 3 - Lane A: an editor merges duplicates and maintains the lists the importers use (Priority: P3)

An editor finds «الأهلي» and «الاهلي المصري» as two teams. They pick both, choose the survivor, see which matches will move, type the confirmation and merge. They do the same for two channels. They add a broadcaster preset and hide a channel name everywhere.

**Why this priority**: Importers that run unattended create duplicates the alias tables don't catch yet; merges keep follows and match links correct. The lists feed the importers and A4.

**Independent Test**: Over WireGuard on the admin, merge two seeded teams and two seeded channels; check the survivor's matches, follows and aliases, and the audit entry. Add and remove a preset and a hidden name, and see the hidden name vanish from match pages in the app.

**Acceptance Scenarios**:

1. **Given** A5, **When** an editor picks 2 or more teams and opens the merge tool, **Then** they choose the survivor and see a preview: each match that will change, the follows that move, and the names that become aliases.
2. **Given** the preview, **When** the editor types the confirmation word, **Then** the merge commits as one change, the duplicates are gone, their names are aliases of the survivor, and A17 shows one audit entry with the counts.
3. **Given** a match that has both duplicates (one home, one away), **Then** the preview flags it and the merge refuses until it's resolved.
4. **Given** A8, **Then** the same merge works for channels (carriages, match links, commentators per channel, frequency history and follows move to the survivor).
5. **Given** another editor changed one of the teams after the preview, **Then** the commit is refused as stale and the preview reloads.
6. **Given** A11, **Then** the editor can add, rename and remove broadcaster presets, and add and remove hidden channel names, with the explanation «القنوات في هذه القائمة لا تظهر على أي مباراة».
7. **Given** O8 is decided (drop Feeds from the app, keep the table), **Then** the admin has no A12 entry and no feeds screen, and the `feeds` table stays untouched.

---

### User Story 4 - Lane B2: the owner runs on their own pipeline only, and alerts reach the right place (Priority: P4)

The owner reads three daily diff reports that show the importers find what the old Firestore data has, then the bridge stops. Alerts no longer all land the same way: a stopped live poller wakes the owner, a source with zero items for one run doesn't.

**Why this priority**: The bridge reads the old project with its API key; retiring it removes the last dependency on Sat Air. It's last because the done check allows a logged reason instead.

**Independent Test**: Run the diff report on the host for three days; with clean results, retire the bridge and see no new `legacy` runs while the other sources keep running. Trigger one alert of each severity and see it arrive where the routing says.

**Acceptance Scenarios**:

1. **Given** a day of imports, **When** the diff report runs, **Then** it lists, for today to +3, matches the bridge has and the pipeline doesn't, matches with fewer channels than the bridge has, and team names the bridge has that resolve to nothing, with counts and a clean / not-clean result.
2. **Given** three consecutive clean days (as defined in FR-037), **When** the owner approves, **Then** the bridge is marked retired, its schedule entry runs nothing, its key is removed from the host, and the runbook says how to bring it back without a deploy.
3. **Given** three clean days don't exist yet at the end of D7, **Then** the shadow run keeps going from the first deploy, the reason is logged in `docs/owner-actions.md` with the gaps found, and the bridge is retired by Lane B2's follow-up task once 3 clean days pass and the owner approves. **Given** the bridge can't run at all (for example the old project refuses its key), **Then** that is the logged reason.
4. **Given** an alert of each severity, **Then** each reaches the destination the routing table gives it, once per problem, with critical alerts sent with sound and warnings silently in the owner's existing Telegram chat, and recoveries and other info in one daily digest there.

---

### Edge Cases

- A carriage is edited and deleted between two syncs: it appears only in the deleted IDs.
- A carriage is deleted then restored (soft delete undone): it comes back as an upsert after its deletion.
- Two writes land in the same instant as a sync page boundary: no carriage is skipped or sent twice across pages (the cursor is a strict order, not a timestamp alone).
- A merge survivor is soft-deleted, or a duplicate is in another sport: the merge is refused.
- A team merge moves a follow that the device already has for the survivor: one follow remains.
- A merged team's old ID is in an app's cache or a share link: its endpoint answers with the survivor (redirect or `survivor_id`), never a bare 404.
- A query of 1 character, only spaces, only punctuation or over 64 characters: no search runs; the client shows the hint, not an error.
- Latin and mixed queries («beIN», «بي ان سبورت»): Latin is matched case-insensitively; the plan decides whether transliteration is in scope (default: not today).
- Search results include a hidden or soft-deleted entity: they never do.
- The bridge is disabled while a `legacy` run is in progress: the run finishes or fails cleanly, and nothing it wrote is undone.
- An alert's destination is unreachable: the alert is logged with the failure and retried, and never blocks the task that raised it.
- The sport switcher's sport has no matches on the day chosen: the switcher stays and S2 shows its empty state for that sport.

## Requirements *(mandatory)*

### Functional Requirements

#### All lanes: carry-over from 006

- **FR-001**: The unchecked tasks of `specs/006-d06-notifications-and-live-center/tasks.md` (T002, T041, T042, T059–T064, T066, T086, T118 and DC1–DC7) MUST come first in each lane's section of 007's `tasks.md`, kept in their own lane. Owner-only items stay in `docs/owner-actions.md` and are not redone by a lane.

#### Lane B1: channel delta sync

- **FR-010**: `GET /v1/channels/sync?cursor` MUST return upserts of satellite carriages only (every satellite, not just the user's) with the `ChannelCarriage` fields except that the satellite is given by its ID (the app already caches the satellites list), the IDs of carriages deleted since the cursor, and a next cursor, in pages with a fixed maximum size. Broadcaster and platform rows with no satellite are not synced. A carriage that loses its satellite or becomes a platform row is reported as deleted; one that gains a satellite is reported as an upsert.
- **FR-011**: The cursor MUST be opaque to clients and give a strict order, so no change is missed or repeated across pages, including changes committed while a client is paging.
- **FR-012**: A deletion MUST stay reportable to a delta sync for at least 30 days. Channels are only ever soft-deleted, so in practice every deletion stays reportable. A cursor that won't decode, or that was issued for an older sync format, MUST get a stable reset error code, and the client starts over.
- **FR-013**: A sync from a current cursor with no changes MUST cost a `304` or an empty page under 1 KB; a sync after one changed carriage MUST be under 5 KB compressed (done check).
- **FR-014**: The sync MUST carry everything S5, S5.2 and S6 need to show a carriage offline, with no further call.

#### Lane B1: search

- **FR-020**: `GET /v1/search?q&types` MUST search teams, competitions, channels, commentators and satellites by their normalized names and aliases, using `ar_normalize` (SD §6.2.4) on both sides.
- **FR-021**: Tests MUST cover each normalization in SD §6.2.4 (أ/إ/آ/ٱ → ا, ى/ئ → ي, ؤ → و, ة → ه, tashkeel, tatweel, punctuation, Latin case), both in the database function and in the query path.
- **FR-022**: Results MUST be grouped by type, ordered by similarity with exact and prefix matches first, capped per type, and exclude hidden and soft-deleted rows. A merged duplicate MUST be found through its alias and return the survivor.
- **FR-023**: Queries under 2 or over 64 characters after normalization MUST be refused with a validation code. Search MUST be rate-limited like the other public reads (SD §8).
- **FR-024**: Each result MUST carry what S14 needs to render the row and its follow shortcut (ID, type, name, logo, and the matched span or enough to highlight it). The commentator sheet reads the existing `GET /v1/commentators/{id}` (profile + upcoming matches); no new endpoint is needed for it.

#### Lane B1: rights holders, sport filter and cache review

- **FR-030**: `GET /v1/rights-holders` MUST accept `satellite_id` and `competition_id` filters and return the list shape S11 uses (logo, name, first competitions with a remaining count, package count).
- **FR-031**: `GET /v1/matches?sport` MUST return the sport asked for, and a client that sends no sport MUST still get football only (spec 006 FR-022). A way for S2 to know which sports have matches in its window MUST exist (a field on the response or a lightweight endpoint; the plan decides).
- **FR-032**: Every cached public response MUST be reviewed: its key includes every query parameter that changes the result and every dataset version it reads, and team and channel merges bump the versions they affect. The review's table goes in `docs/runbooks/response-cache-and-limits.md`.

#### Lane B1: merges and lists (admin API)

- **FR-033**: The admin API MUST offer a merge preview and a merge commit for teams and for channels. The preview lists affected matches, follows, aliases and (for channels) carriages, commentators per channel and frequency history. The commit takes the preview's `If-Match`, runs as one transaction, turns the duplicates' names into aliases of the survivor, moves every reference, deletes the duplicates, writes one audit entry with the counts, bumps the affected dataset versions, and queues no push.
- **FR-034**: A merge MUST be refused when a match would face the survivor against itself, when any entity is soft-deleted or of another sport, or when the caller has neither the editor nor the admin role. Both roles may merge teams and channels; SD §6.5 MUST note that merges are an editor action, not an admin-only destructive bulk action. A preview older than its `If-Match` MUST be refused as stale.
- **FR-035**: A merged duplicate's old ID MUST resolve to the survivor on the public team and channel endpoints.
- **FR-036**: Broadcaster presets and hidden channel names MUST be editable through the admin API (create, rename where it applies, delete), audited, and applied to public reads within 60 s. No feeds endpoint is added (O8: dropped from the app); the `feeds` table and its BISS constraint stay as they are.

#### Lane B2: the bridge

- **FR-037**: A daily diff report MUST compare the pipeline's matches and channel links against the bridge's for today to +3, and record its result per day. A day is clean when no bridge match is missing from the pipeline and no match has fewer channels than the bridge gave it, apart from gaps the report explains (cancelled, other sports, the old data's own errors).
- **FR-038**: After three consecutive clean days and the owner's approval, the bridge MUST be retired: the source marked retired, so its schedule entry starts no run and «تشغيل الآن» refuses it; `SATAIR_FIREBASE_PROJECT_ID` and `SATAIR_FIREBASE_API_KEY` removed from VPS-2's `.env`; and data it already wrote left in place. Bringing it back MUST need no deploy. If three clean days don't exist by the end of D7 (for example because the diffs aren't clean yet), the shadow run MUST start with the first deploy (the bridge running on its schedule and the diff report daily), the reason MUST be logged in `docs/owner-actions.md` (done check), and a follow-up task in Lane B2's section MUST retire the bridge as above once 3 consecutive clean days pass and the owner approves, after D7 merges if need be. If the bridge can't run at all (for example the old project refuses its key), that is the logged reason and the bridge stays off.
- **FR-039**: Removing the bridge MUST NOT stop the other sources or the live poller, and source health in A13 MUST show it as retired, not failing.

#### Lane B2: alert routing

- **FR-040**: Every alert the system sends (sources, live poller, pushes, backups, Uptime Kuma, workers) MUST have one of three severities, routed to the owner's existing Telegram chat: **critical** (live poller stopped, all sources down, backup failed, pushes failing) sent at once with sound; **warning** (one source failing or with zero items, stuck match, other single-part failures) sent at once silently; **info** (recoveries, the daily diff report) collected into one daily digest. The "one alert per problem, then quiet until it recovers" rule stays; recoveries go to the daily digest, as the owner chose. The plan lists every current alert with its severity.
- **FR-041**: A failure to deliver an alert MUST be logged and MUST NOT fail the task that raised it. Alert text MUST hold no secret.

#### Lane A

- **FR-050**: A5 MUST have the merge tool of PB §10 A5: multi-select in the table → choose the survivor → preview of affected matches, follows and aliases → typed confirmation → result with counts. A8 MUST have the same for channels.
- **FR-051**: A conflict or refusal from FR-034 MUST show its Arabic message from the error code, and a stale preview MUST reload.
- **FR-052**: A11 MUST show broadcaster presets and hidden channel names with add, edit and delete, and the explanation text from PB §10 A11.
- **FR-053**: A12 MUST NOT be built (O8: Feeds dropped from the app). PB §10 A12, PB §9 S12 and the delivery plan's D8 row MUST record the decision in the same change, and `docs/owner-actions.md` MUST mark O8 decided on 2026-11-10.
- **FR-054**: Every new screen MUST follow its board in `admin-react/SCREENS.md` at 1440 and 1024 in both themes, with values from tokens only.

#### Lane M

- **FR-060**: S14 MUST follow PB S14 and its board: focused field, recent searches kept on the device (at most 10, removable, clear-all), grouped results with highlights, a shortcut per row (follow for teams, competitions, channels and commentators; add to «أقماري» for satellites), empty state copy, and no search under 2 characters. A commentator tap MUST open a sheet with the commentator's name, photo and upcoming matches, which S17 replaces on D15.
- **FR-061**: S11.1–S11.4 MUST follow PB S11 and their boards, reached from S16 (More) and from S8's rights section, with holder rows showing the first 4 competitions + «+N» and the package count with correct Arabic number forms («باقة» / «باقتان» / «3 باقات»).
- **FR-062**: The S2 sport switcher MUST be hidden when the window has football only, keep football the default, and pass the chosen sport to `/v1/matches` (S13).
- **FR-063**: A local channel table MUST be filled from `/v1/channels/sync` (full on first run, delta after, reset on the reset code) with satellite carriages on every satellite, so changing «أقماري» needs no re-sync. S5, S5.2 and S6 MUST read satellite carriages from it offline, stale-while-revalidate; platform rows keep coming from the online match and channel reads.
- **FR-064**: Digits MUST be Western with tabular figures, frequencies and Latin names MUST be LTR islands, and copy MUST come from PB and the boards.

#### All lanes

- **FR-070**: Runbooks MUST change with the code: `imports-and-sources.md` (the diff report, retiring and restoring the bridge), `source-alerts.md` (severities and routing), `secrets.md` (the bridge key removed), `response-cache-and-limits.md` (the cache review, sync and search limits), `staff-accounts.md` or a content runbook for merges if editors need one, and the `README.md` table.
- **FR-071**: `docs/owner-actions.md` MUST gain D7's section per lane when each lane finishes, including the O8 decision, the three diff reports, the bridge decision and the alert routing, with the "Open now" table kept current.

### Key Entities *(include if feature involves data)*

- **Sync cursor**: an opaque position in the ordered history of carriage changes; a client stores the last one it received.
- **Deleted carriage record**: a carriage ID and when it was deleted, kept at least 30 days so delta syncs can report it (a soft-deleted channel row, which is never removed).
- **Search result**: one entity of one of five types, with its display name, logo, and match span.
- **Merge**: a survivor, one or more duplicates, the preview of what moves, and the audit entry that records it.
- **Broadcaster preset / hidden channel name**: the lists A4 and the importers read (existing since D2).
- **Diff report day**: one day's comparison of bridge vs pipeline, with counts and clean / not clean.
- **Alert route**: a severity (critical, warning, info) and how it reaches the owner's chat (with sound, silent, daily digest).

## Success Criteria *(mandatory)*

### Measurable Outcomes

- **SC-001**: A second channel sync after one changed carriage downloads under 5 KB; a sync with no change, under 1 KB (done check).
- **SC-002**: Every SD §6.2.4 letter variant of a name returns the same first result as the plain form, for 50 names sampled from the snapshot (done check).
- **SC-003**: 95 % of searches return in under 400 ms uncached and under 150 ms cached (SD §11), measured on the deployed host.
- **SC-004**: An editor merges two duplicate teams in under 1 minute from the table, and no match, follow or alias points at a deleted ID afterwards.
- **SC-005**: The bridge has no run after its retirement, while every other source keeps its schedule for 24 h; or the reason it stays is logged (done check).
- **SC-006**: One test alert of each severity reaches its destination within 1 minute, once.
- **SC-007**: S11, S13 and S14 work on a real Android phone and an installed iPhone PWA, matching their boards in both themes (done check).
- **SC-008**: S5 and S6 show synced satellite channels with the device offline after one online launch, on any satellite, including one the user adds while offline.
- **SC-009**: sporteventz and API-Football each have a successful unattended import on the host (done check; carried from 006 T066).

## Assumptions

- **The contract row is partly built already.** `GET /v1/rights-holders/{id}` (D5), the `sport` parameter on `/v1/matches` (D6, FR-022 there), the admin lists endpoints for presets and hidden names (D2), the `feeds` table with its BISS constraint (schema `0001`) and generated `name_norm` columns exist. D7 completes them; the plan checks what's missing. If no schema change is needed, there is no `0010`.
- **The done check's "sporteventz and API-Football import"** is D6's carry-over (T059–T066), not new work; API-Football depends on the owner's key.
- **O8 decided 2026-11-10**: Feeds are dropped from the app and the table is kept, so A12 and S12 are not built.
- **The bridge's state**: the bridge has run unattended on its schedule since D2 (owner-actions D4 T035: every `legacy` slot ran); only D2's manual walk-through, T087, is unticked. Gaps 11 (the owner's own access to the old project returns 403) means the diff report compares against what the bridge itself fetched, not a separate Firestore export. Without three clean days the done check accepts a logged reason, and the shadow run starts on deploy with the retirement as a follow-up (FR-038).
- **Transliteration** (Latin ⇄ Arabic, «bein» → «بي إن») is out of scope; channel aliases cover the common cases.
- **Recent searches** stay on the device and never reach the server (privacy, SD §8).
- **Merges are editor actions** (decided 2026-11-10): editors and admins may merge. They are not reversible in the UI; the preview, typed confirmation and audit entry are the guard.
- **Search covers satellites** with their Arabic and English names; matches are not search results today (PB S14).

### Out of scope (later days)

- S10 follow sheet, S15 competition order/hide, announcements to "followers of X" and maintenance UI (D8).
- Commentator profiles S17 (D15); until then a search row opens the small upcoming-matches sheet (FR-060).
- Admin bug queue (D8), restore drill (D8).

### Dependencies between lanes today

- Lane M's S14 and sync, and Lane A's merge and lists screens, build on Lane B1's contract; both start against the frozen OpenAPI with mocks.
- Lane B2's bridge retirement needs the owner's approval and three diff reports, which start on the first deploy.
- The cache review (FR-032) must include Lane B1's merge endpoints before Lane A's merge goes live.
