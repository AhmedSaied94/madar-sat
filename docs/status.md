# Status

- **Updated:** 2026-12-12 15:55 Cairo, by the session "Madar Sat status documentation".
- **Day:** D7, spec [`007-d07-sync-search-sources`](../specs/007-d07-sync-search-sources/tasks.md), branch `007-d07-sync-search-sources`.

## Lanes

- **B1:** 30/33 · `d07-b1`, pushed, merged with its round-1 fixes (`e24bc89`). Both HIGH findings are fixed: an A13 mapping refreshes `/v1/search`, and a merged duplicate's old name resolves for every importer. The backend suite passed (3196). Left: T003, T004 and T033, the owner's or after deploy.
- **B2:** 18/28 · `d07-b2`, pushed, merged with its round-1 fixes (`5d5aa0e`). The review approved it with notes. Since then: the resolvers fall back to `manual` aliases, a zero-item bridge run doesn't count, the test-alert command prints its reason, and posts retry on timeouts, 429 and 5xx. Left: the LOW notes (one open task); T034–T040 wait on API-Football; T052 and T054 are host work.
- **A:** 14/16 · `d07-a`, pushed, merged with its round-1 fixes (`9d20b70`). The HIGH finding is fixed: an A11 preset edit keeps the version it opened with. Vitest 461/461, e2e 4/4. Left: T055 and T069, the owner's walks after deploy.
- **M:** 2/22 · `d07-m`, pushed (`773f724`), **not merged**. Everything is written: sync with offline S5.2 and S6, S14, S13, the follow write-back and S11 rights. `flutter analyze` is clean. No test has run, because the test box is still down (checked 15:53). It hasn't been reviewed either.

## Merged

- **Spec branch** (pushed): B1, B2 and A with their round-1 fixes; the owner's decisions of 2026-12-12 in the contract, research R1 and R6, data-model and tasks.md.
- **`master`:** nothing from D7. It is still at D6 ([#50](https://github.com/AhmedSaied94/madar-sat/pull/50)).

## Waiting on the owner

- **Start the `flutter-tests` box** (51.20.99.205). Lane M's tests and goldens run there; its review and merge follow.
- **Review `0010` and the contract** with the round-1 notes in [`reviews/`](../specs/007-d07-sync-search-sources/reviews/):
  - `0010` takes its locks with no `lock_timeout`;
  - `meta` is untyped;
  - a placeholder can be a merge survivor;
  - a kept link can keep an importer's source;
  - pending pushes after a channel merge describe the duplicate.
- **Veto or keep the orchestrator's B1-R1-1 choice:** the resolvers read `manual` aliases rather than the merge writing one alias per source.
- **The deploy order:** B1, then B2 with a beat restart, then the admin, then the apps (A-R1-4). It's in owner-actions, not yet in `deploy-and-rollback.md`.
- **T002 and D7's PR to `master`**, plus T034 (the API-Football account) and T003's load-test window. See [owner-actions D7](owner-actions.md#007-d7-sync-search-and-sources).

## Next step

When the test box is up, Lane M runs its suites and goldens there, gets reviewed (`/speckit-review-implementation lane=m`), and merges.
