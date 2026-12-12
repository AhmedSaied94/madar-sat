# Status

- **Updated:** 2026-12-12 14:40 Cairo, by the session "Madar Sat status documentation", which runs the four lanes.
- **Day:** D7, spec [`007-d07-sync-search-sources`](../specs/007-d07-sync-search-sources/tasks.md), branch `007-d07-sync-search-sources`.

## Lanes

All four were stopped overnight at prompts nobody answered and restarted at 14:27. Each pushes its branch when it stops.

- **B1:** 26/31 · `d07-b1`, not pushed yet · T027–T030 committed (`b9bec0a` the cache review, `053e821` every B1 alert names its severity, which B2's T050 follows); now T031 (runbooks, with the corrected `0010` rollback) and T032 (owner actions). T003, T004 and T033 need the owner or a deploy.
- **B2:** 11/21 · `d07-b2`, pushed, **merged into the spec branch** (`a2f7830`) · the retired-source skip (`3c8d84d`), the bridge's daily diff and `report diff` (`99b18f3`) and their runbooks (T051); backend suite green (3098 passed, 1 skipped: the `ast` check held for T050). T050 follows once B1 is merged; T035–T040 wait on T034; T052 and T054 are host work.
- **A:** 13/15 · `d07-a`, pushed, **merged into the spec branch** (`6dd0994`) · done for D7's code: the generated client (T056) and the board screenshots (T067), with the whole admin gate green (Vitest 456/456, e2e 4/4). T055 and T069 are the owner's walks over WireGuard after deploy.
- **M:** 2/22 · `d07-m`, pushed (`773f724`), **not merged: held until its tests pass on the test box** · everything is written: sync, offline S5.2 and S6, S14, S13, the follow write-back and now S11 rights (`a887fb1`), with `flutter analyze` and both literal checks clean. T071 and T091 are ticked; T072–T090 are written but no test of the lane has ever run, because the box is down. Three goldens need making on the box (`sport_switcher`, `search_result_row`, and `s8_competition` again). T070 and T090's device parts are the owner's.

## Merged

- **Spec branch:** the spec, plan and tasks (`3217548`); B2's alert severities, morning digest and source-health severities (`d7fc7bb`); B1's `0010`, endpoints, contract and regenerated clients (`6aaa2b5`); the status file rule (`fe9129e`); the owner's 2026-12-12 decisions in the contract, R1 and tasks.md (`4eb623f`); Lane A's merges, A11 lists, retired card and generated client (`6dd0994`); Lane B2's bridge diff, `report diff` and retired skip (`a2f7830`).
- **`master`:** nothing from D7. It is at D6 ([#50](https://github.com/AhmedSaied94/madar-sat/pull/50)).

## Decided by the owner on 2026-12-12

- `retire-source` audits as `source`; [bridge-and-alerts](../specs/007-d07-sync-search-sources/contracts/bridge-and-alerts.md#retirement-b1-cli-b2-schedule) step 2 now says so, with the VPS-1 command `dc run --rm cli retire-source legacy`.
- The sync's floor is read before a pass's first page ([R1](../specs/007-d07-sync-search-sources/research.md#r1-the-sync-cursor)).
- The bridge diff keeps the contract's `fewer_channels` rule, and a day with no successful bridge run is not clean. Both are listed in owner-actions under D7 · Lane B2.
- Lane branches push whenever a lane stops. Nothing goes to `master` without asking.

## Waiting on the owner

- **Start the `flutter-tests` box** (51.20.99.205; ssh still timed out when Lane M pushed). Lane M's tests and goldens run there, and its merge waits for them.
- **Review `0010` and the contract** before the spec branch goes to `master` (B1's T026 went in without a PR): `backend/alembic/versions/0010_sync_search_merge.py`, [contracts](../specs/007-d07-sync-search-sources/contracts/).
- **T002, the spec PR to `master`**, so lane branches can rebase on it.
- **T034, the API-Football account** and its five checks; also the merge order of B2's alerts PR and B1's T030, and T003's load-test window. See [owner-actions D7](owner-actions.md#007-d7-sync-search-and-sources).

## Next step

Merge `d07-b1` into the spec branch once T031 and T032 are committed, then send B2 to T050.
