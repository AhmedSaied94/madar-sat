# Status

- **Updated:** 2026-12-12 15:47 Cairo, by the session "Madar Sat status documentation", which runs the four lanes.
- **Day:** D7, spec [`007-d07-sync-search-sources`](../specs/007-d07-sync-search-sources/tasks.md), branch `007-d07-sync-search-sources`.

## Lanes

All four were stopped overnight at prompts nobody answered and restarted at 14:27. Each pushes its branch when it stops.

- **B1:** 28/31 · `d07-b1`, pushed, merged into the spec branch (`173913a`) · **review round 1: 2 HIGH** ([b1-round-1](../specs/007-d07-sync-search-sources/reviews/) in `../madar-b1`, not merged yet). Now fixing B1-R1-2 (an A13 name mapping must refresh `/v1/search`'s cache) and a few cheap MEDIUM/LOW items. B1-R1-1 (a merged duplicate's old spelling stops resolving for importers) is fixed in B2's resolver. T003, T004 and T033 are the owner's or after deploy.
- **B2:** `d07-b2`, pushed, **round-1 fixes merged** (`5d5aa0e`) · approved with notes, then fixed: the resolvers read editors' `manual` aliases after the importer's own (B1-R1-1, `f0fd4a3`), a bridge run with zero items doesn't make a day clean, the test-alert command prints why nothing was sent, critical and warning posts retry on timeouts, 429 and 5xx, `send_alert` has no default severity, and the deploy order replaces the alerts-PR wording. Backend suite 3180 passed (the home-box ACL test passes alone on database 0). Left: B2-R1-6 to R1-12 (LOW) as one open task; T035–T040 wait on T034; T052 and T054 are host work.
- **A:** 14/16 · `d07-a`, pushed, **round-1 fixes merged** (`9d20b70`) · A-R1-1 fixed (an A11 preset edit keeps the version it opened with, and a conflict opens `ConflictDialog`), and A-R1-3 (the lists re-read after a refused merge); admin gate green (Vitest 461/461, e2e 4/4). The other MEDIUM/LOW findings are notes. T055 and T069 are the owner's walks after deploy.
- **M:** 2/22 · `d07-m`, pushed (`773f724`), **not merged: held until its tests pass on the test box** · everything is written: sync, offline S5.2 and S6, S14, S13, the follow write-back and now S11 rights (`a887fb1`), with `flutter analyze` and both literal checks clean. T071 and T091 are ticked; T072–T090 are written but no test of the lane has ever run, because the box is down. Three goldens need making on the box (`sport_switcher`, `search_result_row`, and `s8_competition` again). T070 and T090's device parts are the owner's.

## Merged

- **Spec branch:** the spec, plan and tasks (`3217548`); B2's alert severities, morning digest and source-health severities (`d7fc7bb`); B1's `0010`, endpoints, contract and regenerated clients (`6aaa2b5`); the status file rule (`fe9129e`); the owner's 2026-12-12 decisions in the contract, R1 and tasks.md (`4eb623f`); Lane A's merges, A11 lists, retired card and generated client (`6dd0994`); Lane B2's bridge diff, `report diff` and retired skip (`a2f7830`); Lane B1's cache review, severities, runbooks and owner actions (`173913a`); B2's T050 (`4c2d2c1`); Lane A's round-1 fixes (`9d20b70`); Lane B2's round-1 fixes (`5d5aa0e`). On the merged tree: `ruff`, `mypy --strict` (193 files) and the backend suite pass (3140 passed, 1 skipped, on its own Redis database; the home-box ACL test passes on database 0).
- **`master`:** nothing from D7. It is at D6 ([#50](https://github.com/AhmedSaied94/madar-sat/pull/50)).

## Decided by the owner on 2026-12-12

- `retire-source` audits as `source`; [bridge-and-alerts](../specs/007-d07-sync-search-sources/contracts/bridge-and-alerts.md#retirement-b1-cli-b2-schedule) step 2 now says so, with the VPS-1 command `dc run --rm cli retire-source legacy`.
- The sync's floor is read before a pass's first page ([R1](../specs/007-d07-sync-search-sources/research.md#r1-the-sync-cursor)).
- The bridge diff keeps the contract's `fewer_channels` rule, and a day with no successful bridge run is not clean. Both are listed in owner-actions under D7 · Lane B2.
- Lane branches push whenever a lane stops. Nothing goes to `master` without asking.

## Waiting on the owner

- **One decision taken for you, open to veto before `master`:** B1-R1-1. A merge writes the duplicate's old name as a `manual` alias, which no resolver read; the resolvers now fall back to `manual` aliases after their own source (R6's intent), rather than the merge writing one alias per source.
- **Review notes to read with `0010` and the contract** (MEDIUM, not tasks): `meta` is untyped in the OpenAPI (B1-R1-6); `0010` locks `channels` and builds three GIN indexes in one transaction with no `lock_timeout`; a placeholder can be a merge survivor (B1-R1-3); pending pushes after a channel merge describe the duplicate (B1-R1-5); there's no D7 deploy order, and the admin landing before the API breaks A2, A13 and A4 (A-R1-4). Round files: `specs/007-d07-sync-search-sources/reviews/*-round-1.md`.
- **Start the `flutter-tests` box** (51.20.99.205; ssh still timed out when Lane M pushed). Lane M's tests and goldens run there, and its merge waits for them.
- **Review `0010` and the contract** before the spec branch goes to `master` (B1's T026 went in without a PR): `backend/alembic/versions/0010_sync_search_merge.py`, [contracts](../specs/007-d07-sync-search-sources/contracts/).
- **T002, the spec PR to `master`**, so lane branches can rebase on it.
- **T034, the API-Football account** and its five checks; also the merge order of B2's alerts PR and B1's T030, and T003's load-test window. See [owner-actions D7](owner-actions.md#007-d7-sync-search-and-sources).

## Next step

Merge the three lanes' round-1 fixes into the spec branch and drop the `xfail` on B1's merge-then-resolve test. Then Lane M runs its tests on the box once the owner starts it, and merges after them.
