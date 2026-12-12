# Bridge retirement and alert routing, Lane B2 (with B1's callers)

## Alert API (`backend/app/adapters/alerts.py`, B2)

```python
class Severity(StrEnum):
    CRITICAL = "critical"   # posted at once, with sound
    WARNING = "warning"     # posted at once, disable_notification=True
    INFO = "info"           # appended to the day's digest

def send_alert(text: str, *, severity: Severity = Severity.WARNING, client: httpx.Client | None = None) -> bool
```

- **The default.** `WARNING` exists only so B1's callers keep working between the two PRs. A test in `tests/adapters/test_alerts.py` walks the source tree (`ast`) and fails if any call omits `severity`. It turns on once B1's PR lands, as the last task of the day.
- **The digest.** `RPUSH alerts:digest:<Cairo date>`, `EXPIRE` 72 h.
  - `ops.alert_digest` runs at 05:30 UTC on `maintenance`, with a `redis_lock`. It posts yesterday's lines as one silent message headed «ملخص التنبيهات · <date>», split at 4,096 chars, then `DEL`. An empty day posts nothing.
  - If Redis fails while appending, the line is posted at once with `disable_notification=True`, and `alert_digest_fallback` is logged.
- **Returns** `True` when Telegram accepted the post or Redis stored the line. Any exception is caught and logged as `alert_not_sent` (with severity, without the token), and never raised.
- **The "one per problem" state** stays where each caller keeps it today (`live_problems`, `sources.breaker_opened_at`, `last_zero_alert_on`). Routing doesn't change dedupe.

The severity of each existing alert is in [research R9](../research.md#r9-alert-routing).
- **B1 changes the callers** in `app/live/` and `app/notifications/`.
- **B2 changes the callers** in `app/adapters/health.py`, plus the new "every fixture source stopped" critical check there: all of `ysscores`, `livesoccertv`, `yallakora` have `breaker_opened_at` set. Its dedupe is `live_problems` key `fixtures_down`, closed when any of them recovers.

## Daily diff (`ops.bridge_diff`, B2)

- **Beat entry** `bridge-diff` runs at `crontab(minute=30, hour=21)` UTC on `imports`, `bind=True` with the base retry, and `redis_lock("lock:ops:bridge_diff")`.
- **The day.** It computes the Cairo day ending and upserts one `bridge_diff_reports` row by `day`. A re-run replaces it.
- **Rules.** [research R8](../research.md#r8-the-bridges-shadow-run): `missing_matches`, `fewer_channels`, `unresolved_teams`, with explained gaps listed apart. `clean = all three counts are 0`.
- **The info line.** Clean: «تقرير الجسر <date>: نظيف». Otherwise: «تقرير الجسر <date>: مباريات ناقصة N · قنوات أقل N · فرق غير معروفة N».
- **CLI.** `python -m app.adapters.report diff --days N [--json]` prints the last N rows, newest first, with gaps.
  - It exits `0` when there are N consecutive clean days ending yesterday or today.
  - It exits `1` when some are not clean or a day is missing.
  - It writes nothing. That's the module's read-only rule, and the task writes the row.
- **Tests** on Postgres with rows seeded per case:
  - a bridge-only match;
  - fewer channels;
  - a hidden bridge channel (explained);
  - a placeholder (explained);
  - a postponed match (excluded);
  - other sports (excluded);
  - a snapshot `legacy` row before the window (ignored);
  - a re-run that replaces the row;
  - the exit codes.

## Retirement (B1 CLI, B2 schedule)

| Step | Who | What |
|---|---|---|
| 1 | Owner | Reads `report diff --days 3` on VPS-2. Exit `0`, then approves |
| 2 | Owner | On VPS-1, `dc run --rm cli retire-source legacy` (the `cli` service, profile `tools`, in `infra/compose/vps1.yml`, on the D7 image). It sets `sources.retired_at`, audits (`entity='source'`, the entity of A13's run, pause and resume rows; diff `retired_at`) and bumps `sources` |
| 3 | B2 and B1 code | B2: `schedule_fetch` sees a retired source and returns `{"skipped": "retired"}` with no `import_run`, and `ingest` refuses it (`source_retired`). B1: `check_runnable` in `app/services/admin/sources.py` refuses «تشغيل الآن» and resume with `409 source_retired` |
| 4 | Owner | Removes `SATAIR_FIREBASE_PROJECT_ID` and `SATAIR_FIREBASE_API_KEY` from VPS-2's `.env`, then `dc up -d` the workers ([secrets.md](../../../docs/runbooks/secrets.md)) |
| 5 | Owner | Next day: `report runs --hours 24` shows no `legacy` run, and every other source's slots ran (SC-005) |

**To undo:** on VPS-1, `dc run --rm cli unretire-source legacy`; put the two settings back on VPS-2, and `dc up -d` the workers. The code stays for one phase. A13 shows a retired source as «متوقف نهائيًا» with the date, and no resume button.

**If 3 clean days don't exist by D7's close:**
- the bridge keeps running and the diff keeps recording;
- the reason and the latest counts go in `docs/owner-actions.md` (D7 · Lane B2);
- Lane B2's follow-up task (`tasks.md`) does steps 1–5 when the diffs allow (FR-038).

## Kuma (owner, in its UI)

Two Telegram notifications on the same bot and chat:
- **«Madar · critical»**, the existing one: HTTP monitors, `celery-*`, `backup-*`;
- **«Madar · warning»**, with "Send Silently": `scrape-home`.

Kuma can't join the digest, so its "up" messages follow the notification they're on. It's documented in [uptime-kuma.md](../../../docs/runbooks/uptime-kuma.md) §2.
