# Implementation review: 007-d07-sync-search-sources, lane B2, round 1

- Date: 2026-12-12 · Reviewer: Claude Code (Opus 5.5, `claude-opus-5-5`), with two Sonnet layer reviewers (pipelines and security; spec and ops), whose findings were re-checked here
- Branch: `d07-b2` · Base: `3217548` (merge base `3217548`) · Head: `6fe6b71`, plus 0 uncommitted files
- Change: 40 commits, 184 files (151 in other lanes' folders), +20639 −624. **B2's own work: 8 commits** (`a2c8d51`, `f5bce89`, `600959a`, `27e819e`, `3c8d84d`, `99b18f3`, `48b2fc5`, `6fe6b71`), **22 files, +3187 −176**. The rest is B1's, A's and the planning session's, merged into the branch, and is not reviewed here.
- Verdict: **APPROVE WITH NOTES** · CRITICAL 0 · HIGH 0 · MEDIUM 5 · LOW 7

## Checks

All commands are run from `backend/` unless the row says otherwise.

| Check | Command | Result |
| --- | --- | --- |
| ruff | `uv run ruff check .` | exit 0. All checks passed. |
| ruff format | `uv run ruff format --check .` | exit 0. 359 files already formatted. |
| mypy | `uv run mypy --strict app` | exit 0. No issues in 193 source files. |
| pytest, full suite | `TEST_DATABASE_URL=postgresql://madar:changeme@localhost:5434/madar TEST_REDIS_URL=redis://:changeme@localhost:6380/1 uv run pytest -q` | exit 1. 3141 passed and 1 failed, 0 skipped: T050's `ast` test is on. Counts are from the progress line, because `addopts = "-q"` plus `-q` drops the summary. The one failure is `tests/adapters/test_homebox_acl.py::test_a_real_worker_starts_and_answers_inspect_ping` (`NoPermissionError`), expected on Redis database 1: the ACL template pins `&celery:/0.celery.pidbox` to database 0. |
| pytest, home-box ACL on database 0 | the same with `TEST_REDIS_URL=redis://:changeme@localhost:6380/0`, `uv run pytest tests/adapters/test_homebox_acl.py` | exit 0. 8 passed. |
| Coverage, B2's folder | `COVERAGE_FILE=<scratch> … uv run pytest tests/adapters --ignore tests/adapters/test_homebox_acl.py --cov=app/adapters` (database 1) | exit 0. 565 passed. `app/adapters` is at 93% (`alerts.py` 96, `bridge_diff.py` 100, `health.py` 98, `report.py` 84, `schedule.py` 100, `tasks.py` 94), over the 70% bar. |
| Runbook command literals | `infra/scripts/check-doc-commands.sh` (repo root) | exit 0. `ok`. |
| Compose validation | `docker compose -f infra/compose/{vps1,vps2,dev,home-box}.yml --env-file infra/compose/example.env config -q` (repo root) | exit 0 for each of the four files. |
| The test command's failure output | `env -u TELEGRAM_BOT_TOKEN -u TELEGRAM_CHAT_ID uv run python -m app.adapters.alerts test --severity critical` | exit 1, as designed. It prints a bare `alert_not_sent` with no reason ([B2-R1-3](#b2-r1-3-the-test-alert-command-hides-why-it-failed-and-the-runbook-points-at-a-log-that-has-nothing)). |
| Doc anchors | a script over every `](…#anchor)` in the B2-touched docs | Every D7 anchor B2 added resolves. 8 broken links predate the change ([Outside this change](#outside-this-change)). |
| Ways around the checks | grep of the 8 B2 commits for `skip`, `xfail`, `noqa`, `type: ignore` and config changes | The one skip (T050's) is removed in `6fe6b71`. Only test-file `type: ignore[attr-defined]` and one `noqa: ANN001` were added. No ruff, mypy, coverage or CI config changed, and no generated file was edited. |
| gitleaks | — | **NOT RUN**: not installed. A grep of B2's diff for literal keys and tokens found only the test fake `123:abc`. |
| shellcheck, actionlint | — | **NOT RUN**: B2 changed no shell script or workflow. |
| `export-openapi` and client regeneration | — | **NOT RUN**: B2 changed no schema, and the export writes into the worktree. It is B1's check. |

## Findings

### CRITICAL

None.

### HIGH

None.

### MEDIUM

#### B2-R1-1: a critical or warning alert that Telegram doesn't take is never sent again

- Layer: pipelines.
- Source: spec edge case ("An alert's destination is unreachable: the alert is logged with the failure **and retried**") and constitution VII ("loud when it fails").
- Location: `backend/app/adapters/alerts.py:132-162` (`_deliver` makes one attempt and returns `False`); `backend/app/adapters/health.py:203`, `:209`, `:250-251` (the "one per problem" state is written whether or not the send worked).
- Status: CONFIRMED.
- Problem: only the digest retries (`Retryable`). A `critical` or `warning` gets one post with a 5 s timeout. The caller's dedupe state (`breaker_opened_at`, `last_zero_alert_on`, the `fixtures_down` row with `alerted_at`) is set anyway, so nothing tries again.
- Failure scenario: Telegram times out at the moment the third fixture source's breaker opens. `send_alert` logs `alert_not_sent` and returns `False`, while `live_problems.fixtures_down` is stored as alerted. No critical ever rings, and the owner learns that no fixtures are arriving only from A13.
- Fix direction: either retry the post (a bounded retry inside `send_alert` for `critical` and `warning`, or an "unsent" Redis list that a beat task re-posts), or record the edge case as a decision with the owner.

#### B2-R1-2: a bridge run that found nothing still counts as "the bridge ran", so the day can read clean

- Layer: pipelines.
- Source: the owner's 2026-12-12 decision "a day with no successful `legacy` run is not clean" (tasks.md, Lane B2 decisions), and FR-037.
- Location: `backend/app/adapters/bridge_diff.py:271-274` (`BRIDGE_RUNS_SQL` counts `status IN ('succeeded','partial')`); `backend/app/adapters/tasks.py:436` (a run with zero items keeps `status = 'succeeded'`).
- Status: CONFIRMED.
- Problem: health counts a run with pages and zero items as a failure, with the «لم يجد أي عناصر» warning, but its `import_runs.status` stays `succeeded`. So `bridge_runs > 0`. With no bridge matches there are no gaps, and the day is `clean`.
- Failure scenario: the old project's `matchDays` documents change shape or come back empty. Three slots that day return 0 items before the breaker opens. The diff stores `clean = true` with "bridge runs 3", and that day can complete a 3-day streak, so `report diff --days 3` exits 0 on evidence that compared nothing.
- Fix direction: count only bridge runs that brought items (`items_found > 0`), so it matches the health rule's idea of success. Optionally show the bridge's item count in the report line.

#### B2-R1-3: the test-alert command hides why it failed, and the runbook points at a log that has nothing

- Layer: ops.
- Source: T045 (the test entry point), T052 and SC-006, and skill 4.J (every runbook command matches the code).
- Location: `backend/app/adapters/alerts.py:276-280` (`main` sets up no logging); `docs/runbooks/source-alerts.md:38-39`.
- Status: CONFIRMED by running it.
- Problem: `python -m app.adapters.alerts test` runs in its own process with no log configuration. On failure it prints only `alert_not_sent` (the `why`, `status` and `error` extras are lost) and «see the alert_not_sent log line». The runbook says "the worker's log line `alert_not_sent` says why", but `dc exec` output never reaches `dc logs`. `app/cli.py:159` calls `setup_logging()` for the same reason.
- Failure scenario: the owner runs T052's check with a token that ends in a stray newline. They see `alert_not_sent` and `not sent`, and nowhere does `InvalidURL` or `rejected 403` appear to tell them what to fix.
- Fix direction: call `app.workers.logs.setup_logging()` in `main`, or print the reason. Reword the runbook to "the command's own output".

#### B2-R1-4: the runbooks and owner actions still describe a two-PR merge window that no longer exists

- Layer: ops.
- Source: skill 4.J ("a stale runbook is a finding"; "the Open now table is current").
- Location:
  - `docs/runbooks/source-alerts.md:54-57` and `docs/runbooks/on-call.md:56-58` ("Until Lane B1's D7 T030 is deployed… `both_down` and `push` arrive silently");
  - `docs/owner-actions.md:22`, the B2 cell of the D7 "Open now" row ("merge the alerts PR (`a2c8d51`) first and B1's T030 the same day; B1's `0010` before B2's diff PR");
  - `docs/owner-actions.md:794-795`, B2's "Before merge" items about the separate alerts PR and "Between the two deploys".
- Status: CONFIRMED.
- Problem: B1's T030 and `0010` are merged into this branch, and all lanes reach `master` together. The window these passages describe can't happen. What remains is the deploy order (plan step 5: B1, then B2, then the admin).
- Failure scenario: during T052 the owner reads that `both_down` arrives silently and doesn't expect it to ring. Or they wait on an "alerts PR" that will never be opened.
- Fix direction: delete the two runbook paragraphs. Replace B2's merge-order items and its "Open now" text with the deploy order.

#### B2-R1-5: "every alert names its severity" is guarded only for calls literally named `send_alert`, and the default is still there

- Layer: tests and pipelines.
- Source: T050, research R9 ("no default, so every caller chooses") and FR-040.
- Location: `backend/app/adapters/alerts.py:92` and `:95-96` (the `severity=Severity.WARNING` default, with a docstring that still speaks of "the two PRs"); `backend/app/adapters/health.py:177` and `:237` (`notify: Callable[..., bool]`); `backend/tests/adapters/test_alerts.py:613-631` (the name-based `ast` walk) and `:184` (a test pinning the default).
- Status: CONFIRMED. There is no gap today: every call passes a severity.
- Problem: B2's own health alerts go through `notify`, which neither the `ast` walk nor mypy checks. B1 typed its aliases with the `SendAlert` protocol, which does enforce it.
- Failure scenario: a later edit adds `notify("⛔ …")` in `health.py`. It goes out as a silent warning while the suite stays green, so a critical could arrive without sound.
- Fix direction: now that T030 has landed, drop the default so mypy `--strict` covers every call and alias. Type `notify` with a keyword-only `severity` protocol, and remove or rewrite the default test and the stale docstring.

### LOW

- **B2-R1-6: the token-not-in-log assertions can't fail** (CONFIRMED). `backend/tests/adapters/test_alerts.py:147` and `:293` check `caplog.text`, which holds only the formatted message, never the `extra` fields where a leak would land. Fix: assert over each record's `__dict__` and `exc_text`.
- **B2-R1-7: health alerts go out before the ingest commits** (PLAUSIBLE, not a normal path). The sends are at `backend/app/adapters/health.py:203-253` and the commit at `backend/app/adapters/tasks.py:460`. If the commit fails after a critical was sent, the rollback reopens the problem and the next run rings again. The breaker alerts already had this shape. Fix: return the alerts from `record_run` and send them after the commit, as `app/live` does.
- **B2-R1-8: the digest is at-least-once, but its docstring and the runbook say "no line twice"** (CONFIRMED). The docstring is at `backend/app/adapters/alerts.py:184-190` and the runbook line at `docs/runbooks/source-alerts.md:64`. A part Telegram accepted but whose response timed out, or a failed `LTRIM`, is posted again on retry. Also, in `backend/app/adapters/tasks.py:833-835` an older day's refused part stops yesterday's day in the same run. Fix: soften the wording, and post each day independently before raising.
- **B2-R1-9: `ALERTED_SINCE_SQL` scans every run of the source on each good run** (PLAUSIBLE, performance). The query is at `backend/app/adapters/health.py:73-80`, and `import_runs` is indexed on `(source, started_at)`, not `finished_at`. It grows with `livesoccertv-t60`'s roughly 144 runs a day. Fix: bound it on `started_at`.
- **B2-R1-10: the README and one runbook sentence predate D7's alert routing** (CONFIRMED).
  - `docs/runbooks/README.md:103`, setup step 11, still says "the Telegram notification" (singular).
  - `docs/runbooks/README.md:170` still plans `monitoring.md` for D7's alert routing, which now lives in `source-alerts.md` and `on-call.md`.
  - `docs/runbooks/imports-and-sources.md:562` says "until the owner decides how to count those links", but the owner decided on 2026-12-12.
- **B2-R1-11: two owner-action gaps** (CONFIRMED). "Kuma's second notification" (`docs/owner-actions.md:802`) has no task ID. The T054 item (`:804`) leaves out FR-038's "the bridge can't run at all, so that's the logged reason" case.
- **B2-R1-12: small test gaps** (CONFIRMED).
  - `fixtures_down`'s advisory lock is untested.
  - The `display_name` branch of the hidden-name rule in `bridge_diff.LINKS_SQL` is untested.
  - The 200-per-kind cap is tested only for `missing_matches`.

## Requirements

| Requirement | Built in | Proven by | Status |
| --- | --- | --- | --- |
| US4 AS1: the diff lists missing matches, fewer channels and unresolved teams, with counts and clean or not | `bridge_diff.py` (`compute`, `load`, `save`), `tasks.py` `ops.bridge_diff`, `report.py` `diff` | `test_bridge_diff.py`, `test_report.py` | Built, per R8 and the contract: the ending Cairo day's matches, not "today to +3" as the spec words it. The owner's two rules hold. See B2-R1-2. |
| US4 AS2: 3 clean days and approval lead to retirement: no run, key removed, back with no deploy | `tasks.py` `schedule_fetch` and `ingest`; B1's CLI and `check_runnable`; `secrets.md` and `imports-and-sources.md` | `test_tasks.py::TestRetiredSource`, `test_report.py` (retired slots) | Built in code. The retirement itself is T054, open (host). |
| US4 AS3: no 3 clean days means the shadow run goes on and the reason is logged | beat entry `bridge-diff`; owner-actions T054 | `test_bridge_diff.py` (beat entry, task) | Built. The reason is logged at D7's close (T054, open). |
| US4 AS4: each severity reaches its destination once (critical rings, warning silent, info in the digest) | `alerts.py`, `health.py`, beat entry `alert-digest`; Kuma per `uptime-kuma.md` §2 | `test_alerts.py`, `test_health.py` | Built. The host check is T052. See B2-R1-1 and B2-R1-5. |
| FR-037 | as AS1 | as AS1 | Built (B2-R1-2). |
| FR-038 | as AS2 and AS3 | as AS2 | Built in code. T054 is open. |
| FR-039: other sources keep running, and A13 shows "retired" | `schedule_fetch` skips only a retired source; A13 is lanes A and B1 | `test_the_other_sources_keep_their_slots` | Built. |
| FR-040 | as AS4 | as AS4 | Built (B2-R1-5). |
| FR-041: a delivery failure is logged and never fails the task; no secret | `alerts._deliver` and `_append_to_digest` catch everything and log only exception type names | `test_alerts.py` (transport error, rejection, `InvalidURL`, broken setting) | Built. The "retried" part of the edge case is missing (B2-R1-1), and the leak assertions are weak (B2-R1-6). |
| FR-070 (B2's runbooks) | `imports-and-sources`, `source-alerts`, `uptime-kuma`, `on-call`, `secrets`, `README` | `check-doc-commands.sh`, the anchor check, the commands checked against the code | Built (B2-R1-3, B2-R1-4, B2-R1-10). |
| FR-071 (B2's owner actions) | `owner-actions.md`, "D7 · Lane B2" | read | Built (B2-R1-4, B2-R1-11). |
| SC-005 | `report runs` reads a retired source's slots as `retired` | `test_report.py` | Buildable. Checked on the host in T054. |
| SC-006 | `python -m app.adapters.alerts test --severity …` | `test_alerts.py` (the test command) | Buildable. Checked on the host in T052 (B2-R1-3). |
| Edge case: the bridge is disabled while a run is in progress | `ingest` refuses before the run row; a run already ingesting finishes | `test_a_run_in_progress_when_it_is_retired_finishes_and_nothing_is_undone` | Built. |
| Edge case: an alert's destination is unreachable | logged, never blocks the task | `test_alerts.py` | Partly: there is no retry (B2-R1-1). |

## Task audit

Ticked 12 (T041–T051, T053), verified 12, not done 0, partly done 0. The open tasks are genuinely open:

- T034–T039 wait on the owner's API-Football account. There is no `budget.py`, no `api_football.py` and no fixture.
- T040, T052 and T054 are host work after deploy.

No mismatches.

## Owner must review

None of the listed kinds: B2's change has no API contract, migration, auth code, push audience query or UI screen. The rules your retirement decision rests on are in `backend/app/adapters/bridge_diff.py` (`compute`, `pipeline_count`, `BRIDGE_RUNS_SQL`). Read them with B2-R1-2 in mind before you approve a retirement on `report diff --days 3`.

## Outside this change

- **Broken links that predate D7:**
  - `docs/runbooks/on-call.md` → `workers.md#worker-media`, and `pwa-release.md#roll-back-the-live-channel` and `#check-the-mirror` (twice each);
  - `docs/owner-actions.md` → `uptime-kuma.md#4-push-monitors-six`, `firebase-hosting.md#the-hashed-release-layout` and `live-poller.md#a-held-final-score`.
- **B1's stale text:**
  - B1's "Retire or unretire a source" in `docs/runbooks/imports-and-sources.md:189-191` says "until [T049] is deployed, the beat still queues a retired source";
  - B1's merge-order item at `docs/owner-actions.md:762-763`.

  Both are moot now that the lanes ship together. They are B1's to update.
- **Planning documents:**
  - Spec FR-037 and US4 AS1 say the diff covers "today to +3", while research R8 and the contract chose the ending Cairo day. Align the spec text.
  - R8's "22:30 Cairo is 20:30 UTC" misreads the bridge's slots, which are UTC (01:30 to 22:30 UTC). The diff at 21:30 UTC still follows the last slot of the Cairo day, so this is harmless.
  - Quickstart B2's pytest line leaves out `test_report.py` and `test_tasks.py`.
- **The home-box ACL test passes only on Redis database 0:** `infra/redis/users.acl.tmpl` pins `&celery:/0.celery.pidbox`. This predates D7; `f5bce89` only fixed how the test signs in.

## Not reviewed

- **Other lanes' code in the diff** (B1's, A's, M's generated clients and the planning commits; 151 files). This lane depends on B1's `0010` (`sources.retired_at`, `bridge_diff_reports`), `set_retired` and `check_runnable`, and on A's retired card. All are present on the branch and the B2 tests that use them pass.
- **The live behaviour on the hosts:** the sound or silence of the posts, the morning digest, Kuma's second notification, and the first `bridge-diff` row (T052, T054). Nothing is deployed.
- **The checks marked NOT RUN above:** gitleaks, shellcheck, actionlint, and the OpenAPI export with client regeneration.
