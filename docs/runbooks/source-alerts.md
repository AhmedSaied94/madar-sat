# Source alerts

What the importer alerts mean, and what to do about them (Lane B2's T085, research R17, SC-005).
Alerts go to one Telegram chat through a bot, and the same chat receives Uptime Kuma's notifications
([uptime-kuma.md](uptime-kuma.md)). Every alert has a severity (D7 FR-040, research R9), which decides
whether it rings, arrives silently, or waits for the morning digest.

## The two settings

| Variable | Host | What it is |
| --- | --- | --- |
| `TELEGRAM_BOT_TOKEN` | VPS-2 | The bot's token from @BotFather (`123456789:AA…`). Never committed. |
| `TELEGRAM_CHAT_ID` | VPS-2 | The chat or group the bot posts to (a negative number for a group). |

Without both, alerts are written to the worker's log and not sent, so a developer's stack stays
quiet. Every worker reads them from the same `.env`: `worker-imports` (source health),
`worker-live` (the live poller), `worker-notify` (pushes) and `worker-maintenance` (the morning
digest). After setting or changing them, recreate those four:

```sh
ssh madar-vps2
sudo -iu deploy
cd /srv/madar/infra
export IMAGE_TAG=$(cat /srv/madar/current_tag)
dc() { docker compose --env-file /srv/madar/.env -f compose/vps2.yml "$@"; }
dc --profile workers up -d worker-imports worker-live worker-notify worker-maintenance
```

Test it from inside a worker, which proves the token, the chat id and the network in one step. Send
one alert of each severity (SC-006), in the shell above:

```sh
dc exec worker-imports python -m app.adapters.alerts test --severity critical   # rings
dc exec worker-imports python -m app.adapters.alerts test --severity warning    # arrives silently
dc exec worker-imports python -m app.adapters.alerts test --severity info       # waits for tomorrow's digest
```

Each prints `sent` (or `info: stored in today's digest …`) and exits `0`. A failure prints `not sent`
and why, in the command's own output (`dc exec` output never reaches `dc logs`), and exits `1`:

| Output | Means |
| --- | --- |
| `not sent: why=telegram_not_configured` | `TELEGRAM_BOT_TOKEN` or `TELEGRAM_CHAT_ID` is empty in this container: set both and recreate it |
| `not sent: why=rejected status=403` | The bot was never added to the chat, or was removed |
| `not sent: why=rejected status=400` | The chat id is wrong (a group id starts with `-`) |
| `not sent: why=rejected status=401` or `404` | The token is wrong or was revoked |
| `not sent: why=error error=InvalidURL` | The token has a stray newline or space: write it again with none |
| `not sent: why=transport_error error=…` | The container can't reach `api.telegram.org` (DNS, the egress rules, a timeout) |
| `info: the digest couldn't store it (why=…), so it was posted silently now` | Redis failed, and the fallback posted the line at once: check Redis, the alert itself worked |

The critical one should ring within a few seconds, the warning arrive with no sound, and the info
line appear in the next morning's «ملخص التنبيهات» message.

## Severities and the morning digest

| Severity | How it travels | Examples |
| --- | --- | --- |
| **critical** | Posted at once, with sound | the live poller's `both_down`, failing pushes, every fixture source stopped (below), Kuma's HTTP, `celery-*` and `backup-*` monitors |
| **warning** | Posted at once with `disable_notification`: it appears in the chat without ringing | a breaker opened, zero items, one live source failing, a stuck or disputed match, a `robots.txt` change, Kuma's `scrape-home` |
| **info** | Added to the day's digest, posted once the next morning | every recovery («عاد…», «✅…»); the bridge's daily diff, «تقرير الجسر <date>: نظيف» or its counts ([imports-and-sources.md](imports-and-sources.md#the-bridges-daily-diff)) |

[on-call.md](on-call.md#1-read-the-alert-first) lists every message with its severity.

**Until Lane B1's D7 T030 is deployed**, only the importers' source-health alerts (below) and the test
command name a severity. The live poller's, the pushes' and `capture-live`'s alerts, and
their recoveries, still use the default, **warning**: they arrive silently, `both_down` and `push`
included, and none of them goes to the digest yet.

**A failed post.** A post that fails for a passing reason (a timeout, no route, a `429` or a `5xx`) is tried
again after 1 s and after 3 s, and each retry logs `alert_retry`. A refusal that won't change (`400`, `401`,
`403`, `404`: the token or the chat is wrong) isn't retried. After the last try the alert is logged as
`alert_not_sent` with its `attempts`, and the task that raised it carries on. The "one alert per problem"
state is kept anyway (a breaker that opened must stay open), so an alert lost this way isn't sent again:
`dc logs worker-imports | grep alert_not_sent` finds it.

**The digest.** An info line is stamped with Cairo's time and pushed to the Redis list
`alerts:digest:<Cairo date>` (kept 72 h). The `alert-digest` beat entry runs `ops.alert_digest` on
`worker-maintenance` at **05:30 UTC** (07:30 Cairo in winter, 08:30 in summer). It posts yesterday's
lines as one silent message headed «ملخص التنبيهات · <date>», split into more messages at Telegram's
4,096 characters, and removes each part from the list once it is sent. A day with no info lines posts
nothing. A refused part is retried by the task with what is left, so no line is posted twice. The
retry gives up after about half a minute, so each morning's run also posts what the two mornings
before it left, oldest first, each under its own date: an outage at 05:30 delays a day, it doesn't
lose it.

```sh
# VPS-1, in the shell of deploy-and-rollback.md: what today's digest holds so far
day=$(TZ=Africa/Cairo date +%F)
dc exec redis sh -c "REDISCLI_AUTH=\"\$REDIS_PASSWORD\" redis-cli lrange alerts:digest:$day 0 -1"
# VPS-2, in the shell above: post a day's digest now, by hand
dc exec worker-maintenance celery -A app.workers call ops.alert_digest --kwargs '{"day": "2026-11-19"}' --queue maintenance
```

**If Redis is down** when an info line is sent, the line is posted at once, silently, and the worker
logs `alert_digest_fallback`: an alert is never dropped. Without Telegram settings the digest posts
nothing and logs `alert_digest_skipped`; the lines expire after 72 h.

**Delivery failures** never fail the task that raised the alert (FR-041). They are logged as
`alert_not_sent` with the severity and a `why`: `telegram_not_configured`, `transport_error`,
`rejected` (with the HTTP status) or `error` (with the exception's type, for example `InvalidURL` when
the token in `.env` ends in a stray newline or carriage return; a stray space shows as `rejected`). The
token itself is never logged.

## ⛔ المصدر ‹name› متوقف بعد ‹N› محاولات فاشلة

**Warning** (silent). The source's **circuit breaker** opened: N consecutive runs failed (default 3,
`SOURCE_BREAKER_THRESHOLD`). The source is now paused in `sources.breaker_opened_at`, so
`schedule_fetch` skips it entirely until someone resumes it; it does not reset on its own.

1. Read the last runs: A13, or
   `select started_at, status, error, http_errors from import_runs where source = '<name>' order by started_at desc limit 5`.
2. Read the saved pages of a failed run: `import_runs.raw_path` on VPS-2, with `run.json` beside
   them ([imports-and-sources.md](imports-and-sources.md#read-what-a-run-did)).
3. Fix the cause: a changed page is `layout_changed` (the adapter needs a new parse and a new saved
   page in `backend/tests/fixtures/<source>/`); a `403`/`429` is the site blocking the host (move
   the fetch to the other host, below); a `fetch_failed` 404 is usually a moved URL.
4. Resume it in A13 («استئناف»). That clears the breaker and the count and queues one manual run,
   so you see at once whether the fix worked.

Do not clear `breaker_opened_at` by hand in SQL: A13 also resets `consecutive_failures`,
`paused_until` and bumps the `sources` dataset, which is what makes A13's and A2's cards agree.

## ⛔ كل مصادر المباريات متوقفة (ysscores وlivesoccertv وyallakora)

**Critical** (rings). The breakers of all three football sources are open at once, so no new match,
kickoff or channel link arrives until one of them is back. Its "one alert" state is the
`live_problems` row `fixtures_down`: it is sent once, and sent again only after it has closed.

1. Work through each source's breaker as above, starting with the one most likely to be quick (a
   moved fetch or a host block before a parser rewrite).
2. Resume the fixed one in A13. Its first run that brings items closes the problem (a resume alone
   proves nothing), and
   «✅ عاد مصدر واحد على الأقل من مصادر المباريات للعمل.» goes to the next morning's digest.
3. Until then the app still serves what it already has; the live poller and pushes don't depend on
   these three.

```sql
-- VPS-1, psql: the problem's state
select key, opened_at, closed_at from live_problems where key = 'fixtures_down';
```

## ✅ المصدر ‹name› جلب عناصر من جديد

**Info** (in the digest). The first run that brings items after a breaker or zero-items warning for
the same source, found from the runs' own logs since the last success, so a resume in A13 (which
clears the breaker and the count) doesn't hide it. «…والقاطع ما زال مفتوحًا حتى الاستئناف» means a
manual run worked while the breaker is still open: the beat keeps skipping the source until you
resume it in A13.

## ⚠️ المصدر ‹name› لم يجد أي عناصر

**Warning** (silent). A run fetched pages (or planned matches) and found **nothing**: the page shape changed, the site
answered a soft error, or the source is genuinely empty. It counts as one failure and it alerts at
most once per source per Cairo day (`last_zero_alert_on`), so a quiet night does not fill the chat.

1. Check whether the source really has nothing: open its page in a browser, or read the run's saved
   pages.
2. If it does have data, this is a parse problem: treat it as `layout_changed` above.

A zero-items run that had **no pages and no targets** is not an alert: LiveSoccerTV with nothing to
plan is a quiet result, not a fault.

**YallaKora on an empty day.** `yallakora-today` reads one day, so a day the site really has no
matches («لا يوجد مباريات اليوم») counts as a failure on each of its three runs, and the third opens
the breaker. That is rare, because the list covers many leagues. Check the page, then resume in A13.

**sporteventz's quiet days.** It lists about 40 events in two weeks, so a valid answer with no
records is normal: its zero-items alarm waits 7 days after the last run that had records (D6
FR-039). The grace covers only an answer with no records. A changed page fails the run with
`error = layout_changed`, which counts toward the breaker at once, grace or not: a missing access
key or `Records` key, or a sport's answer whose records all fail to read (a renamed `Team1`/`Team2`
or `Sport`, a new `Begin` format; a record with no sport text is `missing_sport`, never another sport). Records skipped as another sport (`football`, `other_sport`) or as a team
playing itself (`same_team_twice`) never fail a run. Every run's `import_runs.log` and `run.json`
carry `parse_skipped`, the refused records counted by reason, so A13 shows why a run failed or came
back light. If the alarm does fire, check the four sport pages in a browser before touching the parser.

## A stopped run is not an alert

`status = 'stopped'` with `error = budget_reached` or `not_configured` means the run stopped on
purpose and sent nothing (D6 FR-035). It sends no Telegram alert, does not touch the breaker, and
`report runs` counts its slot as answered. `not_configured` is the normal state while
`API_FOOTBALL_KEY` is unset; `budget_reached` clears at the provider's daily reset.
`budget_unreadable` is different: Redis was unavailable, the run is `failed`, and it counts.

## Moving a fetch to the other host

If the site blocks the host, move the fetch rather than disabling the source:

1. On VPS-2, set `YSSCORES_FETCH_QUEUE=scrape` (or `LIVESOCCERTV_FETCH_QUEUE=scrape`) in
   `/srv/madar/.env`.
2. Restart the VPS-2 services ([imports-and-sources.md](imports-and-sources.md#switch-where-a-source-fetches)).
3. Resume the source in A13 and watch the next run.

The queue name is the only thing that changes: `schedule_fetch` reads it on every pass.

## The `push` problem

**Critical** (rings); its recovery is info. Besides `fixtures_down` (above, written by
`app/adapters/health.py`), `live_problems` carries one problem key that isn't the live poller's, `push`,
with the copy in `app/live/problems.py` `_OPENED` and
`_CLOSED`. It is not about a source: it opens on a failed push row (or a finished row over the 20 % rate
with at least 10 devices), closes on the next good one, and is read in A13 with the other problems. Test
sends and cancelled rows are ignored, and dead tokens are not failures.

## Alerts that are not about a source

| Message | From | Meaning |
| --- | --- | --- |
| `🔴 <monitor> is DOWN` / `🟢 … is UP` | Uptime Kuma | An HTTP check or a queue heartbeat went quiet. [uptime-kuma.md](uptime-kuma.md) says which monitor means what. Kuma can't use the digest: its "up" messages ring or stay silent with the notification their monitor is on (§2 there). |
| «ملخص التنبيهات · <date>» | `ops.alert_digest` | Yesterday's info lines, once each morning. Nothing to do unless a line says so. A «تقرير الجسر» line is the bridge's diff: read it with `report diff` ([imports-and-sources.md](imports-and-sources.md#read-the-report)). In summer it arrives one morning later, because the diff runs just after Cairo's midnight |
| Nothing at all, while runs are failing | — | The bot is not configured, a worker is down, or the token is malformed: `dc logs worker-imports worker-live worker-notify worker-maintenance \| grep alert_not_sent` shows the `why`. |
| No digest one morning | — | Yesterday had no info lines, or `worker-maintenance` or `beat` was down at 05:30 UTC: `dc logs worker-maintenance \| grep alert_digest`, then post it by hand (above). |
