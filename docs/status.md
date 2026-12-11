# Status

- **Updated:** 2026-12-12 01:41 Cairo, by the session "Madar Sat status documentation".
- **Day:** D7, spec [`007-d07-sync-search-sources`](../specs/007-d07-sync-search-sources/tasks.md), branch `007-d07-sync-search-sources`.

## Lanes

- **B1:** 22/31 · `d07-b1`, not pushed · T005–T026 done (revision `0010`, sync, search, merges, presets, the contract); 2 commits not yet merged (runbook drafts); T027–T031 (cache review, severities at the call sites, runbooks) uncommitted in `../madar-b1`. T003, T004 and T033 need the owner or a deploy.
- **B2:** 5/21 · `d07-b2`, not pushed (no commits past the spec branch) · severities and the digest merged; the bridge diff, `report diff` and the retired skip (T043, T044, T047–T049) uncommitted in `../madar-b2`; then runbooks (T051). T035–T040 wait on T034; T050 waits on B1's T030.
- **A:** 11/15 · `d07-a`, not pushed (3 commits not merged) · merge tool, A11 lists and the retired card done; switching from the hand-written client to the generated one (T056) and taking screenshots (T067), uncommitted in `../madar-a`.
- **M:** 0/22 · `d07-m`, not pushed (6 commits not merged) · nothing ticked yet, but the commits hold the generated client, channel sync with offline S5.2 and S6, S14 search with the commentator sheet, S13's sport switcher and the follow write-back. S11 rights (T075, T086) uncommitted in `../madar-m`.

## Merged

- **Spec branch:** the spec, plan and tasks (`3217548`); B2's alert severities, morning digest and source-health severities (`d7fc7bb`); B1's `0010`, endpoints, contract and regenerated clients (`6aaa2b5`).
- **`master`:** nothing from D7. It is at D6 ([#50](https://github.com/AhmedSaied94/madar-sat/pull/50)).

## Waiting on the owner

- **Review `0010` and the contract** before the spec branch goes to `master` (B1's T026 went in without a PR): `backend/alembic/versions/0010_sync_search_merge.py`, [contracts](../specs/007-d07-sync-search-sources/contracts/).
- **Decide `source` or `sources`** as `retire-source`'s audit entity: the code says `source` (as A13 and A17 do); T014 and [bridge-and-alerts](../specs/007-d07-sync-search-sources/contracts/bridge-and-alerts.md) step 2 say `sources`. See tasks.md "Lane B1 facts".
- **Approve the sync cursor's floor** taken before a pass's first page, not its last ([R1](../specs/007-d07-sync-search-sources/research.md#r1-the-sync-cursor), tasks.md "Lane B1 facts").
- **T002, the spec PR to `master`**, so lane branches can rebase on it.
- **T034, the API-Football account** and its five checks; the merge order of B2's alerts PR and B1's T030; T003's load-test window. See [owner-actions D7](owner-actions.md#007-d7-sync-search-and-sources).

## Next step

Finish B1's T027–T031 and merge `d07-b1`, since B2's T050 waits on T030; then the other three lanes' work in progress.
