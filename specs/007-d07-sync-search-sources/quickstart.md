# Quickstart: D7 validation

How to prove the day's work. Commands use the SSH aliases `madar-vps1` and `madar-vps2`. The runbooks hold the details.

## Prerequisites

- Revision `0009` applied. Lanes are branched from a `master` that holds this spec.
- The bridge running on its schedule (it has since D2), and `TELEGRAM_BOT_TOKEN` / `TELEGRAM_CHAT_ID` on VPS-2.
- 006's open items listed first in each lane (spec FR-001).

## Lane B1

```bash
cd backend
uv run pytest tests/db/test_0010_sync_search_merge.py tests/api/test_channels_sync.py tests/api/test_search.py \
  tests/admin/test_merge_teams.py tests/admin/test_merge_channels.py tests/admin/test_broadcast_presets.py tests/contract -q
uv run alembic upgrade head && uv run alembic downgrade -1 && uv run alembic upgrade head
uv run python -m app.cli export-openapi && git diff --exit-code openapi/
```

| Check | Expect |
|---|---|
| Full sync from no cursor (snapshot) | Every live satellite carriage once across pages, `more: false` on the last page |
| Edit one frequency, soft-delete another, sync from the cursor | 1 upsert + 1 deleted ID, < 5 KB gzipped (SC-001). A second sync gives an empty page < 1 KB with the same cursor, and a third with its `ETag` gives `304` |
| A transaction that started before a sync and commits after it | Its row comes in the next sync (the `xmin` floor) |
| Channel kind changed to platform | Reported in `deleted_ids` |
| Garbled cursor, or a cursor with an old `v` | `400 sync_reset` |
| Search each SD §6.2.4 variant for 50 snapshot names | The same first hit as the plain form (SC-002) |
| «الزملك» | الزمالك among the teams |
| `q` of 1 character or 65 | `422 search_query_invalid` |
| A hidden name, a placeholder, a merged duplicate's old name | Hidden name: absent. Placeholder: absent. Old name: returns the survivor |
| Team merge with a self-match | Preview lists it; commit `409 merge_self_match` |
| Team merge that succeeds | Matches, follows (no duplicates), aliases, external IDs and outbox audiences on the survivor; one audit row; 0 outbox rows added; `GET /v1/teams/<old>` returns the survivor with `meta.merged_from` |
| Channel merge on two satellites | `409 merge_not_duplicates` |
| Edit a team between preview and commit | `409 edit_conflict` with `stale_ids` |
| `PUT /v1/devices/me/follows` with a merged ID | The stored set holds the survivor |
| `/v1/commentators/{id}` twice | The second is served from Redis |

On the host after deploy: time 20 `/v1/search` calls uncached and 20 cached, and record p95 in the PR (SC-003).

## Lane B2

```bash
cd backend
uv run pytest tests/adapters/test_alerts.py tests/adapters/test_bridge_diff.py tests/adapters/test_health.py -q
```

| Check | Expect |
|---|---|
| `send_alert(..., severity=WARNING)` | Posted with `disable_notification: true` |
| `INFO` | Stored in `alerts:digest:<day>`, not posted. `ops.alert_digest` posts one silent message and clears the list |
| Redis down on `INFO` | Posted at once, silently |
| A token with a trailing newline | `False` and `alert_not_sent`, no exception |
| Every call site passes `severity` (once B1's PR lands) | The `ast` test passes |
| A retired source | No `import_run` from its beat entry, and `ingest` refuses it. «تشغيل الآن» is refused with `source_retired` by B1's `check_runnable` |

On the host:
1. Deploy, then wait for the first `bridge-diff` row: `dc exec worker-imports python -m app.adapters.report diff --days 1`.
2. Trigger one alert of each severity with the test command in [source-alerts.md](../../docs/runbooks/source-alerts.md), and check the sound, the silence and the next morning's digest (SC-006).
3. After 3 clean days: the [retirement steps](contracts/bridge-and-alerts.md#retirement-b1-cli-b2-schedule). The next day, `report runs --hours 24` shows no `legacy` run, and every other source ran (SC-005).
4. If the 3 clean days aren't there by the close, log the counts and the reason in `docs/owner-actions.md`.

## Lane A

```bash
cd admin
pnpm orval && pnpm typecheck && pnpm lint && pnpm test && pnpm build && ./scripts/check-literals.sh && ./scripts/check-token-copy.sh
```

Over WireGuard after deploy:
1. In A5, select two seeded duplicate teams → merge → check the survivor's matches and A17's entry. Time it from the table: under 1 minute (SC-004).
2. Do the same for two channels on one satellite in A8.
3. In A11, add, rename and delete a preset, then add a hidden name and check it vanishes from a match in the app within 60 s.
4. Attach the 1440 screenshots in both themes.

## Lane M

```bash
cd app
dart run swagger_parser && dart run build_runner build -d && flutter gen-l10n
RTEST_HOST=flutter-tests rtest test/features/search test/features/rights test/features/frequencies test/core/db test/goldens
```

On an Android phone and an installed iPhone PWA (SC-007, SC-008):
1. On S14, search «اهلي», «الأهلى», «قناه». Follow a team from the results, remove a recent search, and open a commentator.
2. On S11, go by satellite → holder → S11.4, then by competition.
3. On S2, on a day with sporteventz events, the switcher appears; switch and come back. On a football-only day, there's no switcher.
4. Launch once online, turn on airplane mode, and check S5.2 and S6 for a satellite you just added.
5. With network logging on, check the second launch's sync download (SC-001).

## Done check (owner)

- A second channel sync downloads < 5 KB.
- Search matches Arabic letter variants.
- sporteventz and API-Football import (006 T066).
- The bridge is retired, or the reason it can't be is logged.
- S11, S13, S14 on a device.
