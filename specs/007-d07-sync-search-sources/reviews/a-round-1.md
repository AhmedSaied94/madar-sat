# Implementation review: 007-d07-sync-search-sources, lane A, round 1

- Date: 2026-12-12 · Reviewer: Claude Code (Opus 5.5); layer subagents on Sonnet (spec, admin/UI, security, tests/ops), every finding re-opened and re-checked here
- Branch: d07-a · Base: 6aaa2b5 (merge base 6aaa2b5) · Head: f8469db, plus 0 uncommitted files
- Change: 6 commits, 43 files (0 in another lane's folders), +2708 −122
- Verdict: CHANGES REQUESTED · CRITICAL 0 · HIGH 1 · MEDIUM 6 · LOW 11

## Checks

All run from `admin/`, one at a time.

| Check | Command | Result |
|---|---|---|
| Generated client is current | `pnpm orval` then `git status --porcelain` | exit 0; `src/api/generated/` unchanged, tree clean |
| Generated client not hand-edited | `git log --oneline 6aaa2b5..HEAD -- admin/src/api/generated` | no commits touch it |
| Types | `pnpm typecheck` | exit 0 |
| Lint | `pnpm lint` | exit 0; 0 errors, 6 warnings, all in A4 files older than D7 |
| Unit and component tests | `pnpm test --maxWorkers=2` | exit 0; 41 files, 456 tests passed |
| Build | `pnpm build` | exit 0; the usual chunk-size warning |
| Literals | `./scripts/check-literals.sh` | exit 0; no raw visual literals |
| Token copies | `./scripts/check-token-copy.sh` | exit 0; copies match `madar-design` |
| Playwright smoke | `pnpm e2e` (mock mode: Prism and its own Vite on :5179) | exit 0; 4 passed |
| Screens at 1024 and the retired card | Playwright against Prism with a scratch config outside the repo (not committed): A5 with the merge tool and A11 at 1024 in both themes, A2 and A13 with a retired source at 1440 dark | exit 0; captured and compared (below) |
| Ownership | `review-scope.sh --json --lane a --base 6aaa2b5` | 43 files, all `a` or `shared`; `tasks.md` diff only in `## Lane A` |
| Bypasses | grep of the diff for `.skip(`, `.only(`, `eslint-disable`, `@ts-expect-error`, `@ts-ignore`, `any`, config or threshold changes | none |
| Coverage | none | NOT RUN: `admin/` has no Vitest coverage provider. D7 is inside the constitution's D1–D10 bar, which for the admin is Zod schemas for every response plus the Playwright smoke test; both hold |
| Backend, app, infra CI | none | not triggered: the change has no files there |

## Previous round

None: this is round 1.

## Findings

### CRITICAL

None.

### HIGH

#### A-R1-1: A11's preset rename sends the version it reads at save time, so a retry silently reverts another editor's change

- Layer: admin (4.G) · Source: constitution VI (`If-Match` on every admin mutation), contracts/admin-screens.md "A11" ("The writes send `If-Match` from the item's `version`"), product doc §10 common admin states (conflict dialog «عدّل ‹user› هذا العنصر — اعرض التغييرات») · Location: `admin/src/features/lists/PresetsSection.tsx:98-105`, `admin/src/features/lists/PresetForm.tsx:234-238`, test `admin/src/features/lists/ListsPage.test.tsx:205-235` · CONFIRMED
- Problem: `save` looks the preset up in the live list when the editor presses «حفظ» (`current = presets.find(...)`), and uses that row both as the `If-Match` version and as the baseline `presetPatch` diffs against. The form keeps the values it opened with (`useForm` reads `defaultValues` once). Whenever the list is read again while the form is open, the version moves to the other editor's while the form still shows the old values, so the next save carries a patch that undoes their change under their own version.
- Failure scenario: editor 1 opens «تعديل ON Sport» and replaces only the logo. Editor 2 renames it to «ON Sport 1». Editor 1 saves: `409 edit_conflict`, the form says «راجع التغييرات قبل الحفظ» but shows nothing new, and the list is re-read. Editor 1 presses «حفظ» again: the patch is now `{name: "ON Sport", logo_asset_id: …}` under editor 2's version, the server accepts it, and the rename is gone. The same happens with no conflict at all if the list is re-read while the form is open (deleting another preset in A11 does it, as does React Query's refetch on reconnect). The test at `ListsPage.test.tsx:205` asserts this rebase as the intended behaviour.
- Fix direction: keep the preset's version and original values from the moment the form opens, send that version, and on `edit_conflict` show the current server values the way the other editors do (`ConflictDialog`, as in `TeamEditor.tsx:225`), rebasing only when the editor chooses to. Replace the test at :205 with ones that fail today.

### MEDIUM

#### A-R1-2: A17 shows a merge's audit diff as before → after pairs it isn't

- Layer: admin, tests · Source: spec US3 scenario 2 ("A17 shows one audit entry with the counts"), `docs/runbooks/content-merges.md:25` (Lane A's own text sends admins there for the merged IDs) · Location: `admin/src/features/audit/diff.ts:19-27` · CONFIRMED
- Problem: `diffChanges` treats every 2-element array as `[old, new]`. B1's merge row is not field pairs: `{merged_ids, counts, duplicates, matches, external_ids, survivor_competition_ids, moved_rows, aliases_added}` (`backend/app/services/admin/merge.py:334-337, 474-480`). `diff.ts` predates D7, but merge rows are new and the lane's runbook now depends on reading them there. No test renders a merge row.
- Failure scenario: a survivor in two competitions gives `survivor_competition_ids: [3, 17]`, shown as «3 → 17», as if the competition had changed; a merge of two duplicates shows `merged_ids` and `duplicates` the same way. Nothing is lost in the database, but the audit view misstates the record an admin reads to undo a wrong merge.
- Fix direction: render non-pair values of a `merge` row (or any row whose value isn't a field pair) as one value, with a test using a real merge diff.

#### A-R1-3: A commit whose outcome is unknown, or that finds the records gone, leaves the lists stale

- Layer: admin · Source: contracts/admin-screens.md "Merge tool, After" (lists invalidated), FR-051 · Location: `admin/src/features/merge/MergeDialog.tsx:179-188` · CONFIRMED
- Problem: the catch only sets a refusal. `network_error` after the request was sent and `invalid_response` after a `200` can mean the merge was applied; `merge_entity_not_found` means someone else already merged or deleted a record. None of them invalidates the teams or channels list or the matches lists, and the copy says «حدّث القائمة» with nothing in the tool that does it.
- Failure scenario: the response to a commit is lost on a flaky WireGuard link. The server merged; the table still lists the deleted duplicates, the commit button stays enabled and each retry answers `404 merge_entity_not_found`.
- Fix direction: on any refusal other than a clean `edit_conflict` or `merge_self_match`, invalidate the same keys as `useRefreshAfterMerge` and re-read the preview (or end the step), with a test per code.

#### A-R1-4: No deploy-order or rollback note for the admin's new dependency on the D7 API

- Layer: ops (4.J) · Source: CLAUDE.md "Runbooks" (a change to how something is deployed or rolled back updates its runbook in the same change), plan "Order of work" step 5 · Location: `docs/runbooks/deploy-and-rollback.md` (no D7 section; D6's is at :136), `docs/owner-actions.md:757` (one prose sentence) · CONFIRMED
- Problem: the generated Zod schemas require `retired_at` on every source and `version` on every preset. `admin.yml` and `backend.yml` both deploy on the same push to `master` with nothing ordering them, and the admin's checks finish first.
- Failure scenario: after the D7 merge the new admin is live against the D6 API for the minutes the backend job takes: A2 (the landing page), A13 and A4's preset choices answer `invalid_response`. If the backend's health check fails and it rolls back automatically (constitution IX), the admin stays broken until someone also rolls it back, and no runbook says so.
- Fix direction: add "D7's deploy order" beside D6's: the backend first, check `/admin/api/sources` carries `retired_at`, then the admin; on a backend rollback to before D7, swap the admin's `current` back too. Add it as an "After merge" item in D7 · Lane A.

#### A-R1-5: The tests don't pin scenario 5's new ETag or scenario 4's channel specifics

- Layer: tests (4.I) · Source: 4.I ("if I flip this condition, does a test fail?"), spec US3 scenarios 4 and 5 · Location: `admin/src/features/merge/MergeDialog.test.tsx:57-59, 158-172, 187-206`, `admin/src/features/merge/queries.ts:28-39` · CONFIRMED
- Problem: every preview in the tests answers the same `PREVIEW_ETAG`, so setting `structuralSharing` back to true (which would hand back the stale ETag when a re-read body is equal) fails nothing, and the stale-preview test never commits again. The channel test asserts only the `links` tile: dropping `frequency_changes`, `follows` or `aliases_added` from the channel counts, invalidating the wrong list after a channel merge, or not clearing A8's selection all pass.
- Failure scenario: a later refactor turns structural sharing back on; after an edit the preview doesn't show, the second commit sends the old `If-Match` and gets `edit_conflict` forever, with the suite green.
- Fix direction: give the re-read preview a new ETag and assert the second commit's `If-Match`; assert the channel counts, `['/admin/api/channels']` invalidation and A8's selection reset.

#### A-R1-6: T055's screenshots are left to the owner, though they need no deploy

- Layer: spec (4.A) · Source: FR-001 (carried tasks stay in their lane), T055 · Location: `specs/007-d07-sync-search-sources/tasks.md:261`, `docs/owner-actions.md:770` · CONFIRMED
- Problem: T055 (006 T086) asks the lane to compare A15, A16, A17, A8's «سجل التردد» and A13's stopped runs with their boards at 1440 and 1024 in both themes and attach the screenshots. Only its WireGuard walk needs a deploy. The lane took T067's screenshots itself against Prism, but lists T055's whole comparison as an owner "Before merge" item.
- Failure scenario: the PR reaches the owner with no 006 screenshots, and the comparison the lane could do is pushed to the owner.
- Fix direction: take T055's screenshots against Prism as for T067 and leave only the walk to the owner.

#### A-R1-7: A preset's Latin name is concatenated into a visible Arabic heading

- Layer: ui (4.F) · Source: constitution III (Latin channel names are isolated LTR islands, never concatenated into Arabic strings), admin/CLAUDE.md "RTL, digits and copy" · Location: `admin/src/i18n/ar.ts:793`, used at `admin/src/features/lists/PresetsSection.tsx:184` · CONFIRMED
- Problem: `deleteTitle(name)` builds «حذف «${name}» من الجهات الجاهزة؟» as one string, though `ConfirmDialog`'s `title` is a `ReactNode` and could take a `<bdi>`. The same pattern already exists in older copy (`ar.ts:1143, 1155, 1196`), so this follows a convention rather than starting one.
- Failure scenario: a name that starts with a digit (for example «2M») follows Arabic text as an Arabic number and can display reordered in the heading. Most names render correctly.
- Fix direction: pass the name as its own `<bdi>` node in the title.

### LOW

#### A-R1-8: The commit can be enabled while the preview shows an error

`admin/src/features/merge/MergeDialog.tsx:165-166, 246`: `ready` doesn't check `preview.isError`. After `edit_conflict` and a failed re-read, React Query keeps the old body and ETag, so retyping «دمج» enables the commit with no preview on screen. The server refuses the stale `If-Match`, so nothing merges. Add `preview.isSuccess` to `ready`. CONFIRMED.

#### A-R1-9: A refused preview is retried, then offers a retry that can't succeed

`admin/src/features/merge/queries.ts:28-39` inherits the app's `retry: 1`, so a deterministic `409 merge_not_duplicates` or `404 merge_entity_not_found` is sent twice, and the error block's «إعادة المحاولة» (`MergeDialog.tsx:249`) repeats it. Turn retries off for 4xx and drop the retry for those codes. CONFIRMED.

#### A-R1-10: The alias chips list every duplicate, whatever `aliases_added` says

`admin/src/features/merge/MergeSummary.tsx:113-123` draws each duplicate's name under «تصبح أسماءً بديلة», but the server skips a name that already resolves (`merge.py` `_alias_names`), so two teams both named «الأهلي» show the chip beside a «0» tile. Show the names only when `aliases_added > 0`, or ask B1 for the list. CONFIRMED.

#### A-R1-11: A17 can't filter A11's changes

`admin/src/features/audit/AuditPage.tsx:31-40`: the lane added A17 labels for `broadcast_presets` and `hidden_channel_names` (`ar.ts`) but not the filter entries, so an admin can't list A11's audited writes. CONFIRMED.

#### A-R1-12: The hidden-name form skips RHF + Zod, and its removal path isn't pinned

`admin/src/features/lists/HiddenNamesSection.tsx:23-48` is a `useState` field with no length rule (T064 and constitution VIII name RHF + Zod; an over-long name gets a server `422` toast). The removal test (`ListsPage.test.tsx:331-337`, handler at :70-72) uses «beIN 4K», so dropping `encodeURIComponent` at `HiddenNamesSection.tsx:91` fails nothing; a name that is exactly `.` or `..` can't be removed, because the browser normalizes the path. CONFIRMED.

#### A-R1-13: A rename refused with `broadcast_preset_not_found` leaves the edit state behind

`admin/src/features/lists/PresetsSection.tsx:111-116, 161`: `editing` stays `{mode: 'rename'}` after the row disappears, so if the list is then empty, the empty state is suppressed. Clear `editing` on that code. CONFIRMED.

#### A-R1-14: Small reuse and constant drift

The channel survivor card formats the frequency by hand in a plain mono `<bdi>` (`admin/src/features/channels/ChannelsPage.tsx:41-43`) where A8's table uses `FrequencyReadout`; `merge.tooMany` hard-codes «11» (`ar.ts`) beside `MAX_MERGE_ROWS` (`MergeBulkAction.tsx:154`). CONFIRMED.

#### A-R1-15: Focus and keyboard edges of the merge panel

The close button isn't disabled while committing, unlike «إلغاء» and Escape (`MergeDialog.tsx:206-213`); focus is lost when the commit button gives way to «تم» (:276-283); the windowed matches list's scroll box has no `tabIndex` (`WindowedList.tsx:227-232`), so browsers that don't make scroll boxes focusable can't scroll 200 rows by keyboard. CONFIRMED.

#### A-R1-16: At 1024 the table beside the merge tool is 292 px wide

Measured against Prism at 1024: the table's box is 292 px for 519 px of content and scrolls sideways; the panel is complete and the merge works, so the screen is usable (constitution VIII), as the lane recorded. The panel is `self-start` and not sticky, and focusing it scrolls a long table back to the top. Consider stacking or overlaying the panel below `xl`. CONFIRMED.

#### A-R1-17: No screenshot of A13's retired card or A2's tile

delivery-plan §8.1 item 12 asks for a screenshot next to the PNG for UI work; the contract only names A5 and A11, and the lane attached none for A13 or A2. Captured in this review against Prism (1440, dark): the card reads «متوقف نهائيًا · 10 ديسمبر» in the neutral tone with only «السجل», and A2's figure leaves the retired source out, as the contract says. CONFIRMED.

#### A-R1-18: Docs nits

`docs/owner-actions.md:761` dates T056 2026-12-11, while tasks.md and commit 74db7c1 say 2026-12-12; the T055 "Before merge" item (:770) has no link; `docs/runbooks/content-merges.md:25` says filtering A17 by «فريق» shows "one entry per merge", but A17's rows show no action, so the merge is the entry whose diff has `merged_ids`. The history can't show the tests failing first: 860443c, 2ca18ea and ea6308f were committed within seconds of each other. CONFIRMED.

## Requirements

| Requirement | Built in | Proven by | Status |
|---|---|---|---|
| US3-1: pick 2+ teams, choose the survivor, preview matches, follows, aliases | `features/teams/TeamsPage.tsx`, `features/merge/MergeDialog.tsx`, `MergeSummary.tsx`, `MergeBulkAction.tsx` | `MergeDialog.test.tsx:83, 103`; `TeamsPage.test.tsx:291-345` | Built |
| US3-2: typed «دمج» commits as one change; A17 shows one entry with the counts | `MergeDialog.tsx:165-192`; A17 `features/audit/diff.ts` | `MergeDialog.test.tsx:113`; no A17 merge test | Built; A17 misframes the diff (A-R1-2) |
| US3-3: a match with both teams is flagged and the merge refused | `MergeSummary.tsx:57-85`, `MergeDialog.tsx:165` | `MergeDialog.test.tsx:137, 151` | Built |
| US3-4: the same merge for channels | `features/channels/ChannelsPage.tsx`, `merge/queries.ts` | `ChannelsPage.test.tsx:488, 517, 529`; `MergeDialog.test.tsx:187` | Built; channel specifics thinly asserted (A-R1-5) |
| US3-5: a stale preview is refused and reloads | `MergeDialog.tsx:181-185`, `queries.ts:35` | `MergeDialog.test.tsx:158` | Built; new ETag not pinned (A-R1-5) |
| US3-6: A11 presets add, rename, delete; hidden names add, remove; the explanation | `features/lists/*` | `ListsPage.test.tsx:87-383` | Built; rename's `If-Match` wrong after a re-read (A-R1-1) |
| US3-7: no A12 entry or feeds screen | `features/shell/navigation.ts`, `app/App.tsx` | `navigation.test.tsx:37`; `App.test.tsx:101, 112` | Built |
| FR-050 merge tool on A5 and A8 | as US3-1, US3-4 | as above | Built |
| FR-051 refusals in Arabic, stale preview reloads | `i18n/ar.ts` (`errorCopy`, `merge.notDuplicates`), `MergeDialog.tsx` | `MergeDialog.test.tsx:158-250` | Built; uncertain outcomes don't refresh (A-R1-3) |
| FR-052 A11 with add, edit, delete and the explanation | `features/lists/*` | `ListsPage.test.tsx` | Built (A-R1-1) |
| FR-053 A12 not built | `navigation.ts`, `App.tsx` (`NotFound`) | as US3-7 | Built (lane's part; the docs part is T002) |
| FR-054 boards at 1440 and 1024, both themes, tokens only | the screens above | screenshots in `screenshots/lane-a/`; this review's 1024 captures; `check-literals.sh` | Built, with the recorded differences below |
| A13 retired source (contract admin-screens "A13") | `features/sources/SourcesPage.tsx`, `features/dashboard/DashboardPage.tsx` | `SourcesPage.test.tsx:421-470`; `DashboardPage.test.tsx:159` | Built |
| FR-070 runbook "Through the screen" | `docs/runbooks/content-merges.md`, `README.md` | read against the code | Built; deploy order missing (A-R1-4) |
| FR-071 owner actions D7 · Lane A | `docs/owner-actions.md:755-780`, "Open now" row | read | Built |
| SC-004 merge under a minute from the table | the merge tool | T069, after deploy | Not verifiable before deploy |

## Task audit

Ticked 13 (T056–T068), verified 12, not done 0, partly done 1.

| Task | Claim | Found |
|---|---|---|
| T064 | A11 with RHF + Zod forms, `If-Match` from `version` | The preset form is RHF + Zod; the rename's `If-Match` and baseline come from the list at save time (A-R1-1), and the hidden-name field is plain state (A-R1-12) |
| T067 | checks run, boards compared, 1440 screenshots attached to the PR | Checks green and the screenshots committed; attaching them to the PR is an owner item, as `docs/owner-actions.md` says |
| T055 (unticked) | 006's screens against their boards, then the walk | The screenshot half needs no deploy and could be done in-lane (A-R1-6) |
| T069 (unticked) | the WireGuard walk | Correctly open: needs a deploy |

## Board differences recorded by Lane A

Judged against `madar-design/admin-react/screens/02-content/Teams.png`, `Lists.png` and `Channels.png`, the lane's screenshots and this review's captures.

| Difference | Justified? |
|---|---|
| «دمج» in the selection bar, not the board's «دمج المحدد» header button | Yes: contract admin-screens ("the bulk bar shows «دمج»") and the DataTable README ("selected … bulk bar appears"), which ranks above a screen PNG |
| The typed «دمج» inside the panel, not a `ConfirmDialog` | Yes: the board draws it in the panel and wins on visuals; product doc §10's typed confirmation holds |
| No match count, source IDs, «مكرر محتمل» or short codes (bS1, ON1) | Yes: `TeamItem`, `ChannelItem` and `BroadcastPreset` carry none of them, and inventing them would break principle II. The contract's survivor card names a match count, so this is a contract gap for B1 and the owner, which owner-actions already asks about |
| Count tiles and dated match rows in the preview | Yes: the contract asks for "the counts" and each match's date, teams and side |
| No drag handle in A11 | Yes: research R7 and product doc A11, presets have no order |
| At 1024 the table beside the tool scrolls sideways | Acceptable: no 1024 board exists and the merge completes in the panel (A-R1-16) |
| The shell's WireGuard pill and nav badges | Outside this change: they predate D7 |
| Not recorded: the alias line's copy differs from the board's («ينتقل الاسم البديل ومعرّف LST»); A8 reuses A5's panel | Acceptable: the preview carries no per-name source IDs, and the contract says A8 has "the same" tool |

## Owner must review

No API contract, Alembic migration, auth or push-audience code is in this change. The UI screens, each next to its board:

- A5 with the merge tool: `screenshots/lane-a/a5-merge-1440-{dark,light}.png` against `madar-design/admin-react/screens/02-content/Teams.png`; the differences above.
- A8 with the merge tool: `a8-merge-1440-{dark,light}.png`; there is no merge board for A8, so check it reads as A5's panel and that the frequency on the survivor card is plain text (A-R1-14).
- A11: `a11-lists-1440-{dark,light}.png` against `Lists.png`; and A-R1-1's rename behaviour.
- A13's retired card and A2's tile against `Sources.png` and `Main.png`: no lane screenshot (A-R1-17).
- The `/feeds` not-found page (no board) and the new copy the lane lists under "The copy not on the boards" in `docs/owner-actions.md`.
- `admin/src/api/http.ts:145-158`: the response schemas registered for the seven D7 operations, the boundary validation every call goes through.

## Outside this change

- `backend/app/api/admin/lists.py:183` (B1): the hidden-name `DELETE` route is `{name}`, not `{name:path}`. A name containing `/` is sent as `%2F`, which the server decodes before routing, so it may be impossible to un-hide from A11. PLAUSIBLE; B1 to confirm.
- `admin/index.html:5`: the CSP allows `img-src 'self' https:`, broader than constitution V's "only the media host". Predates D7.
- `admin/src/features/dashboard/DashboardPage.tsx:36-43`: A2's tile labels a neutral stopped source (not configured, budget reached) «سليم», where A13 names the reason. Predates D7; the lane only added the retired branch.
- A17's list rows show no action, so a merge reads like an edit until opened. Predates D7.
- `docs/product-business.md` §10 A0 still lists «الفيدات» in the sidebar line, while the A12 row says it isn't built (O8). Planning's T002.
- A5's table columns differ from the board (matches count, source IDs, aliases). Predates D7.
- Committed artefacts: the six PNGs (~720 KB) are in the repo, as the brief for this lane asks; the script that took them isn't committed.

## Not reviewed

- T069: the WireGuard walk, SC-004's timing and a hidden name vanishing from the app need a deploy.
- Coverage: no coverage provider in `admin/` (see Checks).
- Browsers other than Chromium; A8's merge at 1024; A13 and A2 in light theme.
- B1's merge, preset and source endpoints themselves (B1's review); only what the admin depends on was read.
- Whether the tests were seen failing first: the history doesn't record a red run (A-R1-18).
