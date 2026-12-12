# On-call

What to do when Telegram or Uptime Kuma says something is wrong, in the order that finds the cause
fastest (D4 T038, FR-013). Every row points at the runbook that owns the fix instead of copying it,
so this page stays one screen.

It is written for a public launch: the API is reachable by strangers, the PWA is served from the
mirror, and imports run unattended. None of the fixes below is destructive; the destructive ones
(restoring a database, rebooting a host) live in their own runbooks.

## Before you start

- WireGuard, and the values from `docs/runbooks/hosts.env`:

  ```bash
  set -a; . docs/runbooks/hosts.env; set +a     # VPS1_IP, VPS2_IP, KUMA_HOST, PWA_HOST
  ssh ubuntu@10.8.0.1                           # VPS-1; VPS-2 is `ssh -J ubuntu@10.8.0.1 ubuntu@$VPS2_VCN_IP`
  ```

- The two shells the commands below assume:

  ```bash
  # VPS-1
  sudo -iu deploy && cd /srv/madar/infra
  export IMAGE_TAG=$(cat /srv/madar/current_tag 2>/dev/null || echo none)
  dc() { docker compose --env-file /srv/madar/.env -f compose/vps1.yml "$@"; }

  # VPS-2
  sudo -iu deploy && cd /srv/madar/infra
  export IMAGE_TAG=$(cat /srv/madar/current_tag 2>/dev/null || echo none)
  dc() { docker compose --env-file /srv/madar/.env -f compose/vps2.yml "$@"; }
  ```

- The Kuma UI: `https://<KUMA_HOST>` over WireGuard ([uptime-kuma.md](uptime-kuma.md)). Hovering a
  monitor shows its last ping's `msg`, which is where the importer and the backup scripts put their
  own words.

## 1. Read the alert first

Every alert has a severity (D7 FR-040): **critical** rings, **warning** arrives silently, **info**
waits for the next morning's «ملخص التنبيهات» digest. §3 gives each alert's severity, and
[source-alerts.md](source-alerts.md#severities-and-the-morning-digest) explains the digest.

| Message | Severity | Comes from | Means |
| --- | --- | --- | --- |
| `🔴 <name> is down` (Telegram, from Kuma) | critical; warning for `scrape-home` | Uptime Kuma | The monitor's own check failed, or a push monitor stopped pushing. The interval is what told it: an HTTP monitor fails on its next poll, a push monitor after 300 s (workers) or 25 h (backups). Its `🟢 … is UP` follows the same notification, so it rings too ([uptime-kuma.md §2](uptime-kuma.md#2-the-telegram-notification)). |
| `⛔ كل مصادر المباريات متوقفة (…)` | critical | `app.adapters.health` | All three fixture sources' breakers are open ([source-alerts.md](source-alerts.md#-كل-مصادر-المباريات-متوقفة-ysscores-وlivesoccertv-وyallakora)). |
| `⛔ المصدر ‹name› متوقف بعد ‹N› محاولات فاشلة` | warning | `app.adapters.health` | The breaker opened: N consecutive failed runs ([source-alerts.md](source-alerts.md#-المصدر-name-متوقف-بعد-n-محاولات-فاشلة)). |
| `⚠️ المصدر ‹name› لم يجد أي عناصر` | warning | `app.adapters.health` | A run succeeded but found nothing, at most once per source per Cairo day ([source-alerts.md](source-alerts.md#️-المصدر-name-لم-يجد-أي-عناصر)). |
| `ملخص التنبيهات · <date>` | info (posted silently) | `ops.alert_digest` | Yesterday's recoveries («عاد…», «✅…») and the bridge's daily diff line («تقرير الجسر …»), once at 05:30 UTC. |

Kuma is the only thing that fires when a whole host or queue is silent; the Telegram messages only
cover one source. If both arrive, work the Kuma one first: a dead worker explains the sources it
served.

**Until Lane B1's D7 T030 is deployed**, the live poller's and the pushes' alerts don't name a
severity yet, so they arrive as silent warnings, `both_down` and `push` included. Watch the chat
rather than waiting for a sound in that window.

## 2. Where the logs are

| What | Command |
| --- | --- |
| The public API | `dc logs --tail 200 api-public` (VPS-1); `api-admin`, `caddy`, `worker-media` the same way |
| Caddy's access log and its errors | `docker logs --tail 200 madar-caddy-1` |
| The import workers and `beat` | `dc logs --tail 200 worker-imports beat` (VPS-2); also `worker-scrape`, `worker-maintenance`, `worker-notify` |
| The home box's scrape worker | `sudo docker compose --env-file /srv/madar/.env -f /srv/madar/infra/compose/home-box.yml logs --tail 200 worker-scrape` ([home-box.md](home-box.md#start-and-check-the-worker)) |
| The backups | `journalctl -u backup-db.service -n 50` on VPS-2; `journalctl -u 'backup-media*' -n 50` on VPS-1 |
| The backup timers | `systemctl list-timers 'backup-*' --no-pager` on either host |
| Whether imports actually ran | `dc exec worker-imports python -m app.adapters.report runs --hours 48` ([§3](#3-the-alerts)) |

Every service logs JSON with a `ts`, and the importers add `source` and `run`. `docker compose logs
--since 2h` narrows a window; `grep '"level": "ERROR"'` finds the failures.

## 3. The alerts

| Alert | Severity | What it means | First check | Fix |
| --- | --- | --- | --- | --- |
| `api-public` | critical | Caddy, the public app or the database connection is down; every app read fails | `curl -fsS https://api.$VPS1_IP/healthz` and `dc ps` on VPS-1; the log line names the failing dependency | [deploy-and-rollback.md](deploy-and-rollback.md#roll-back) if the last deploy did it, [workers.md](workers.md) if PostgreSQL or Redis is unhealthy |
| `media` | critical | Caddy's `/srv/media` or the disk; channel logos and match images stop loading | `curl -sI https://media.$VPS1_IP.sslip.io/logo/<xx>/<a known file>.webp`; `df -h /srv/media` | [workers.md](workers.md#worker-media) for the rehoster, [backups.md](backups.md) for the disk |
| `pwa` | critical | Firebase Hosting does not serve the live shell | `curl -sI https://<PWA_HOST>/index.html` | [pwa-release.md](pwa-release.md#roll-back-the-live-channel): the previous release is one Firebase rollback away |
| `pwa-mirror` | critical | Caddy's `/srv/app-mirror` or `release-check.txt` is missing, so first loads fall back to Firebase (the Spark quota) | `curl -s https://app.$VPS1_IP/release-check.txt` and compare with `release.json` on the live channel | [pwa-release.md](pwa-release.md#check-the-mirror); if the folder is gone, re-run the release job for that tag |
| `scrape-home` | warning (Kuma's silent notification) | The home box's `scrape_home` queue isn't draining, so ysscores and LiveSoccerTV fetches wait | `scrape-home`'s `msg` in Kuma (the count), then the box's worker | [home-box.md](home-box.md#when-the-worker-hangs), or move the fetch ([§4](#4-a-source-is-blocked)) |
| `celery-maintenance`, `celery-imports`, `celery-notifications`, `celery-live` | critical | That queue has no worker, so its tasks pile up in Redis | `dc ps` on VPS-2, then `dc logs --tail 100 <the worker>` | [workers.md](workers.md#deploy-vps-2); a stopped `beat` alone shows as `celery-maintenance` and nothing scheduled |
| `backup-db` | critical | Last night's database backup did not report | `systemctl list-timers 'backup-*'`; `journalctl -u backup-db.service -n 50`; `restic snapshots --tag db --latest 3` | [backups.md](backups.md#run-one-by-hand). A backup with no push URL now refuses to run, so an empty `KUMA_PUSH_URL_BACKUP_DB` is the first thing to check |
| `backup-media`, `backup-media-weekly` | critical | The media mirror or the weekly snapshot did not report | The same journal check on VPS-1, plus `/srv/media` free space | [backups.md](backups.md#run-one-by-hand) |
| `⛔ المصدر ‹name›` | warning | The source failed N times in a row and is paused | `import_runs` for that source, then the run's `log` | [source-alerts.md](source-alerts.md) (the breaker section): fix or wait, then resume in A13. If it is a blocked host, [§4](#4-a-source-is-blocked) |
| `⛔ كل مصادر المباريات متوقفة` | **critical** | The breakers of `ysscores`, `livesoccertv` and `yallakora` are all open: no new match, kickoff or channel link arrives | `select name, breaker_opened_at from sources where name in ('ysscores', 'livesoccertv', 'yallakora')` | [source-alerts.md](source-alerts.md#-كل-مصادر-المباريات-متوقفة-ysscores-وlivesoccertv-وyallakora): fix and resume the quickest one in A13; its first run with items closes the problem |
| `تغيّر شكل صفحة ‹source›` | warning | A live page failed validation, so that source is out and users stay on the others or the clock | `live_problems`, then the saved page in `raw_ref` | [live-poller.md](live-poller.md#updating-a-parser-from-a-saved-page): not urgent; a parser fix from the saved page |
| `ظهرت حالة غير معروفة في ‹source›` | warning | A live row has a status nobody has seen, likely extra time or penalties. The source stays in use, and that status is left out | `unknown_statuses` in the latest `live_poller` run's `log`, then the saved page in `raw_ref` | [live-poller.md](live-poller.md#updating-a-parser-from-a-saved-page): add the wording within 5 days, before the page is pruned |
| `المصدر ‹source› متوقف`, `كل المصادر المفعّلة متوقفة` | warning; **critical** for `كل المصادر المفعّلة متوقفة` | A live source failed `LIVE_DOWN_AFTER_FAILURES` cycles, or all enabled ones are unusable and matches are on the clock | `live_source_state` and the `live_poller` runs' `error` | [live-poller.md](live-poller.md): closes by itself; blocks are never worked around |
| `المصادر مختلفة على نتيجة المباراة ‹id›` | warning | Usable scores differed past the wait, or when the match finished; the accepted score stays | `match_source_readings` for that match, against the broadcast | [live-poller.md](live-poller.md#full-time): a manual status in A3 if needed |
| `المباراة ‹id› بلا قراءة حديثة` | warning | The watchdog moved a `feed` row to the clock. Several at once: `worker-live` stopped. Postponed matches never send this, and neither does a row past kickoff + 150 min that reached its second half | `dc ps worker-live`, `dc logs --tail 200 worker-live` | [live-poller.md](live-poller.md) |
| `أُنهيت المباراة ‹id› عند الحد الزمني` | warning | No source closed the match, so the watchdog finished it on its last score | The score against another source | [live-poller.md](live-poller.md#stuck-matches): correct it in A3 if needed |
| `توقف التسجيل قبل نهايته`, `التسجيل: …` | warning; info for the start, the end and a source that returns | A `capture-live` run stopped, or a source failed or went quiet during it. Only during a capture, and users aren't affected | `docker logs madar-capture`, `df -h /srv/raw` | [live-poller.md](live-poller.md#the-capture) |
| `تغيّر ملف robots.txt للموقع ‹host›` | warning | A site's rules differ from the committed copy | The diff against `backend/app/live/robots/` | [live-poller.md](live-poller.md): update the deny list |
| `⚠️ المصدر ‹name›` | warning | A run succeeded and found nothing | The same `report runs` output, and the source's page by hand | [source-alerts.md](source-alerts.md) (the zero-items section): a layout change is a parser fix with a saved-page test |
| «تقرير الجسر <date>: …» in the digest | info | The bridge's daily diff for that Cairo day: «نظيف», the three counts, or «لم ينجح أي تشغيل للجسر» when no `legacy` run brought items. Nothing is broken: it is the evidence for retiring the bridge | `dc exec worker-imports python -m app.adapters.report diff --days 3` on VPS-2 | Nothing to fix tonight. Judge each gap ([imports-and-sources.md](imports-and-sources.md#read-the-report)): a `fewer` line is often a false positive ([the limit](imports-and-sources.md#fewer-counts-only-the-links-the-pipeline-brought)) |
| A slot is missing in `report runs` | none: not an alert | The schedule fired but no run row exists: the queue had no consumer, or the fetch never reached `ingest` | `dc logs worker-imports beat` for `scheduled`/`skipped`, and whether it names `scrape_home` | [§4](#4-a-source-is-blocked) |
| A run is `stopped` | none: no alert is sent | It stopped on purpose and sent nothing: `budget_reached` or `not_configured` (D6 FR-035). No alert is sent, and it is not a gap in `report runs` | `import_runs.error` for that source, and `API_FOOTBALL_KEY` on VPS-2 | [source-alerts.md](source-alerts.md#a-stopped-run-is-not-an-alert): set the key or wait for the provider's reset. `budget_unreadable` is a real failure (Redis) |

The report is the evidence for the last two rows:

```bash
dc exec worker-imports python -m app.adapters.report runs --hours 48       # exits 1 on a gap
dc exec worker-imports python -m app.adapters.report coverage --days 4
```

A slot is `missing` when no `import_runs` row started within five minutes of it, and `manual` when
an audited «تشغيل الآن» or resume queued that run. Both are explained in [imports-and-sources.md](imports-and-sources.md#read-what-a-run-did).
A retired source's slots after its `retired_at` read `retired` and aren't flagged
([imports-and-sources.md](imports-and-sources.md#the-bridge-after-retirement)).

## 3b. A push row failed

A notification delivery problem opens the `push` problem in `live_problems`, so it reaches the same
alert channel: one **critical** alert when it opens, and one info line in the next digest when it
closes. It opens when a row ends `failed`, or when
a finished row with at least 10 devices had more than 20 % failures, and closes on the next finished row
under that rate. A test send and a cancelled row never alert, and a dead token is not a failure.

Read the row first: `SELECT id, type, status, error, sent, failed FROM notification_outbox ORDER BY id DESC LIMIT 10;`
`error` is a short reason (`late`, `type_off`, `no_net_change`, `score_fell`, `match_finished`) or the push
service's text, such as `FCM 503`. A service-level error is the FCM path: check the key and
`dc logs worker-notify` ([push-notifications.md](push-notifications.md)), then use the safe re-send there.
A reason that names a behaviour (`late`, `type_off`) means nothing is broken: the switch or the clock
stopped it, and the row's presence is the answer to "why did nothing go out?".

## 4. A source is blocked

"Blocked" means the source answers 403/429 or a captcha from the machine that fetched it. The fix is
to move the fetch, not to raise the retry count:

| Where | How | When |
| --- | --- | --- |
| To the home box (default) | `YSSCORES_FETCH_QUEUE=scrape_home`, `LIVESOCCERTV_FETCH_QUEUE=scrape_home` in `.env`, both hosts' workers healthy, the box's timer running ([home-box.md](home-box.md)) | ysscores only answers a residential address (R21) |
| To VPS-2 | The same two variables set to `scrape` in VPS-2's `.env`, then `dc up -d worker-scrape` | The box is offline and the source tolerates a datacenter IP |
| `yallakora` | Nothing to move: it always fetches from VPS-2 on `scrape`. Keep it paused in A13 and tell B2 | A 403 from VPS-2 also threatens the live poller, which shares the host and its bucket ([imports-and-sources.md](imports-and-sources.md#yallakora)) |
| `sporteventz` | Nothing to move: it fetches from VPS-2 on `scrape`, one request per 700 ms. Pause it in A13 if it blocks | It is optional until D7; the owner may drop the source ([imports-and-sources.md](imports-and-sources.md#sporteventz)) |
| To the bridge | Before its retirement, leave `legacy` (the Sat Air bridge) enabled; it needs nothing on the home box. Once retired, bring it back: put `SATAIR_FIREBASE_PROJECT_ID` and `SATAIR_FIREBASE_API_KEY` back in VPS-2's `.env` and recreate the workers, then `dc run --rm cli unretire-source legacy` on VPS-1, in that order, and start one run from A13 ([imports-and-sources.md](imports-and-sources.md#bring-the-bridge-back)). No deploy is needed | The source is down and the fixtures are already in Sat Air. Retire it again once the source is back ([imports-and-sources.md](imports-and-sources.md#retire-the-bridge)) |

The variables and the per-source commands are in
[imports-and-sources.md](imports-and-sources.md#switch-where-a-source-fetches).

While a fetch queue has no consumer, the tasks expire after two hours and nothing is replayed: a
gap in `report runs` is the visible result. Restore the consumer, then start one run by hand from A13
to close it.

## 5. A mirror alert

`pwa-mirror` red usually means one of three things, in this order:

```bash
curl -sS https://app.$VPS1_IP/release-check.txt              # the hash the release job wrote
curl -sSI -H 'Origin: https://<FIREBASE_PROJECT_ID>.web.app' \
  https://app.$VPS1_IP/r/<hash>/main.dart.js                 # 200, immutable, CORS, content-encoding
curl -sS https://<PWA_HOST>/release.json                     # the hash the live shell asks for
```

- **`release-check.txt` is stale or 404:** the release job's copy step failed; re-run it for that tag
  (`gh run rerun <id>`), or copy it by hand as [pwa-release.md](pwa-release.md#check-the-mirror) shows.
- **`main.dart.js` 404s:** the folder was pruned or never copied. The live shell still names the
  hash, so restore the folder (re-run the release job) rather than rolling Firebase back.
- **The two hashes differ:** the mirror is ahead of Firebase or behind it. If the live shell names a
  hash the mirror has, users still work (Firebase serves the files). Otherwise roll the live channel
  back to the previous release ([pwa-release.md](pwa-release.md#roll-back-the-live-channel)).

An empty `release.json` mirror value means the build was a preview (own origin); that is not an
alert.

## Check

- `curl -fsS https://api.$VPS1_IP/healthz` answers `{"db": "ok", "redis": "ok"}`.
- `dc ps` on both hosts shows every service `healthy`, and exactly one `beat` on VPS-2.
- `report runs --hours 6` exits 0, or every flagged slot has a line in the incident.
- The Kuma monitor you started from is green, and its `msg` is today's.

## If it fails

| Symptom | Do |
| --- | --- |
| Telegram is silent while Kuma is red | Kuma's notification is unset or failing: [uptime-kuma.md §2](uptime-kuma.md#2-the-telegram-notification). A red monitor with no Telegram is the dangerous state |
| No Kuma alert at all, and the host is unreachable | [break-glass.md](break-glass.md); Oracle may have stopped the instance |
| A push monitor goes red every night at the same minute | The job never runs: `systemctl list-timers` and `journalctl -u <unit>`; the timers are installed by the bootstrap, not by a deploy ([backups.md](backups.md#check-last-nights-backup)) |
| A source stays paused after a fix | Resume it in A13 ([imports-and-sources.md](imports-and-sources.md#pause-resume-and-the-breaker)); the breaker does not clear itself |
| The mirror is unreachable from outside but fine on the host | The certificate or the firewall: [tls-certificates.md](tls-certificates.md), then [exposure-check.md](exposure-check.md) |
