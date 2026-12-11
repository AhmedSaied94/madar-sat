# Status

- **Updated:** 2026-12-12 01:55 Cairo, by the session "Madar Sat status documentation", which now runs the four lanes (the "Madar Sat D7 implementation" session's lane agents stopped on a network error on 2026-12-11).
- **Day:** D7, spec [`007-d07-sync-search-sources`](../specs/007-d07-sync-search-sources/tasks.md), branch `007-d07-sync-search-sources`.

## Lanes

Lane branches stay unpushed until the owner says lanes may push.

- **B1:** 22/31 · `d07-b1`, not pushed · T005–T026 done (revision `0010`, sync, search, merges, presets, the contract); now finishing T027–T032 (cache review, severities at the call sites, runbooks, owner actions). T003, T004 and T033 need the owner or a deploy.
- **B2:** 5/21 · `d07-b2`, not pushed (nothing new committed) · **stopped, waiting on the owner**: an edit to the intro of `docs/runbooks/imports-and-sources.md` was refused at a permission prompt. Uncommitted in `../madar-b2`: the bridge diff, `report diff` and the retired skip (T043, T044, T047–T049), whose own tests pass, with `ruff` and `mypy --strict` clean; the whole suite hasn't run. Left: the ticks, the rest of T051 (on-call, secrets, source-alerts, the runbook index), its owner actions, the gate, the commits. T050 waits on B1's T030; T035–T040 on T034.
- **A:** 11/15 · `d07-a`, not pushed (3 commits not merged) · merge tool, A11 lists and the retired card done; now committing the switch to the generated client (T056) and the board screenshots (T067).
- **M:** 0/22 · `d07-m`, not pushed (6 commits not merged, nothing new committed) · **stopped, waiting on the owner**: writing S11's widget test (`app/test/features/rights/rights_page_test.dart`) was refused at a permission prompt. Uncommitted in `../madar-m`: S11's domain, providers, holder row and view tests, S8's holder list on `MadarListGroup`. Sync, offline S5.2 and S6, S14, S13 and the follow write-back are committed but have never run, because the test box is down. Left: S11's pages and widget tests (T075, T086), a review of T072–T089, T091.

## Merged

- **Spec branch:** the spec, plan and tasks (`3217548`); B2's alert severities, morning digest and source-health severities (`d7fc7bb`); B1's `0010`, endpoints, contract and regenerated clients (`6aaa2b5`); the status file rule (`fe9129e`).
- **`master`:** nothing from D7. It is at D6 ([#50](https://github.com/AhmedSaied94/madar-sat/pull/50)).

## Waiting on the owner

- **Say whether Lane B2 goes on**, and whether to skip or change the refused intro edit in `docs/runbooks/imports-and-sources.md`. Also: the contract runs `retire-source` on VPS-2 (`dc exec worker-imports`), B1's runbook on VPS-1 (`dc run --rm cli`).
- **Say whether Lane M goes on with S11**, starting with the widget test it was refused (`app/test/features/rights/rights_page_test.dart`), or how else.
- **Start the `flutter-tests` box** (51.20.99.205, ssh timed out at 01:42). Lane M can't tick anything until its tests run there.
- **Say whether lane branches may be pushed** (the status file rule says yes; the owner's 2026-12-12 instruction said ask first).
- **Review `0010` and the contract** before the spec branch goes to `master` (B1's T026 went in without a PR): `backend/alembic/versions/0010_sync_search_merge.py`, [contracts](../specs/007-d07-sync-search-sources/contracts/).
- **Decide `source` or `sources`** as `retire-source`'s audit entity: the code says `source` (as A13 and A17 do); T014 and [bridge-and-alerts](../specs/007-d07-sync-search-sources/contracts/bridge-and-alerts.md) step 2 say `sources`. See tasks.md "Lane B1 facts".
- **Approve the sync cursor's floor** taken before a pass's first page, not its last ([R1](../specs/007-d07-sync-search-sources/research.md#r1-the-sync-cursor), tasks.md "Lane B1 facts").
- **The bridge diff's `fewer_channels` rule** (before B2 deploys): one `match_channels` row per channel keeps whoever linked first, and LiveSoccerTV never takes over a bridge link (`backend/app/adapters/livesoccertv_links.py` `_reconcile_links`), so nearly every bridge match counts as having fewer channels and `report diff --days 3` may never exit `0`. B2 builds the contract's rule as written; the other option is LST logging the bridge links it also listed, with no migration. B2 also counts a day with no successful bridge run as not clean, unlike the contract. See tasks.md under Lane B2.
- **T002, the spec PR to `master`**, so lane branches can rebase on it.
- **T034, the API-Football account** and its five checks; the merge order of B2's alerts PR and B1's T030; T003's load-test window. See [owner-actions D7](owner-actions.md#007-d7-sync-search-and-sources).

## Next step

Merge `d07-b1` into the spec branch once T027–T032 are committed, then send B2 to T050.
