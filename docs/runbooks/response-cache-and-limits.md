# Response cache and rate limits

What the public API caches, for how long, how to turn the cache off, and how the `/v1` limits work — including what a carrier-grade NAT false positive looks like. Background: system-design §6.3.2, constitution V and VI, research R10–R11, and `backend/app/api/cache.py` and `backend/app/api/ratelimit.py`.

## The response cache

The cache key is the response's own weak `ETag`, which already holds the route, the normalized query, the dataset versions the route reads, `MEDIA_BASE_URL` and the contract version. The serialized envelope is stored at `rc:<etag>` and served as is on a hit, with the same `ETag`/`Cache-Control`/`Vary` headers. Nothing is ever deleted by key scan: a write bumps a dataset version (`dataset_versions`), so the next request computes a different tag and misses. The old key expires on its own TTL.

Route by route (D7's cache review, research R10). The route id is what `cache.TTL_S` and the `ETag` use; a
bucket adds the clock to the tag, for payloads whose status is derived from the time.

| Route | Route id | TTL | Datasets in the tag | Bucket |
| --- | --- | --- | --- | --- |
| `/v1/matches` | `matches` | 60 s | matches, channels, satellites, competitions, teams, commentators | 60 s |
| `/v1/matches/{id}` | `match_detail` | 15 s | the same | 15 s |
| `/v1/live` | `live` | 15 s | matches, live | 15 s |
| `/v1/satellites` | `satellites` | 300 s | satellites, channels | none |
| `/v1/satellites/{id}/channels` | `satellite_channels` | 300 s | channels, satellites | none |
| `/v1/channels/sync` | `channels_sync` | 300 s | channels; the `cursor` is in the key | none |
| `/v1/channels/{id}` | `channel` | 300 s | channels, satellites, matches, competitions, teams, commentators | 60 s |
| `/v1/search` | `search` | 300 s | teams, competitions, channels, commentators, satellites; the key uses the normalized `q`. It also reads the alias tables, so each alias writer bumps the entity's dataset (below) | none |
| `/v1/teams` | `teams` | 300 s | teams, competitions, matches, channels, satellites, commentators | none |
| `/v1/teams/{id}` | `team_detail` | 300 s | the same | 60 s |
| `/v1/competitions` | `competitions` | 3600 s | competitions, rights_holders | none |
| `/v1/competitions/{id}` | `competition_detail` | 300 s | competitions, rights_holders, matches, teams, channels, commentators, satellites | 60 s |
| `/v1/rights-holders`, `/v1/rights-holders/{id}` | `rights_holders`, `rights_holder_detail` | 3600 s | rights_holders, satellites, competitions | none |
| `/v1/commentators/{id}` | `commentator_detail` | 300 s | commentators, matches, channels, satellites, competitions, teams | 60 s |
| `/v1/devices*` | none | never cached: `Cache-Control: no-store`, no `ETag` | | |

What the D7 review changed and what it left:

- `/v1/commentators/{id}` used the route id `commentator`, which isn't in `TTL_S`, so it was never stored.
  It's `commentator_detail` now. Its `ETag` changed once on that deploy, which costs each client one full read.
- `competition_detail` now also reads `commentators` and `satellites` (its matches name a commentator and its
  rights holders their satellites), and `channel` reads `commentators`. Both were already bounded by their
  60 s bucket, so this is correctness on paper, at no cost.
- Left as is: `matches` and `match_detail` don't read `live`. The poller bumps only `live`, so status and
  score on those two lag by their bucket (60 s / 15 s), within system-design §11. The app merges `/v1/live`
  for the live budget. Adding `live` would empty the `matches` cache every 15 s during play.
- A name mapped in A13's queue writes an alias, so it bumps the mapped entity's dataset (`teams`,
  `competitions` or `channels`) besides `unresolved_names`: `/v1/search` finds the name at once, and every
  route that shows the entity revalidates (B1-R1-2). It used to bump only `unresolved_names`, which left
  the search on its stored answer.
- A team merge bumps `teams, matches`, and a channel merge `channels, satellites, matches`
  ([content-merges.md](content-merges.md)). Every route that shows a team or a channel reads at least one of
  them, so each one's tag changes at once.

Rules the code keeps:

- A body over `RESPONSE_CACHE_MAX_BYTES` (default 512 KB) is not stored; the route still answers normally.
- A Redis error is a miss, logged as `cache_lookup_failed` / `cache_store_failed`; a cache outage never becomes a 5xx.
- An editor's save bumps a version, so the admin edit → client ≤ 60 s promise holds without deleting anything.
- `304` behaviour is unchanged: `If-None-Match` matching the computed tag is answered before the route runs.

Log lines on the `api-public` service: `cache_hit`, `cache_miss`, `cache_skip_large`, `cache_lookup_failed`, `cache_store_failed`.

### Turn it off

In VPS-1's `/srv/madar/.env`:

```text
RESPONSE_CACHE_ENABLED=false
```

Then `dc up -d --force-recreate api-public` and check `curl -fsS http://127.0.0.1:8000/healthz`. Every read then goes to the database; the ETags and 304s stay exactly the same. Turn it back on the same way. A size change is `RESPONSE_CACHE_MAX_BYTES` (bytes) and needs the same restart.

## The channel sync and search

### `/v1/channels/sync`

The app's offline channel table (S5.2, S6) updates by delta from this route (`backend/app/services/channel_sync.py`,
research R1 and R2). The app runs it at launch and on resume, at most every 10 minutes (R11).

- **What it sends.** Carriages with a satellite: `satellite` rows and the `terrestrial` rows on the «DVB T2»
  row, the same rows `/v1/satellites/{id}/channels` lists, without hidden names applied. A row that is
  soft-deleted (a merged duplicate channel is), a placeholder, or now a platform comes as a deleted id.
  The first sync (no cursor) sends live rows only and no deleted ids.
- **Limits.** Pages of at most 500 upserts and deleted ids together; `meta.more: true` means call again at
  once with `meta.next_cursor`. A cursor is at most 200 characters and never expires: soft-deleted rows
  are kept, so a cursor from months ago still gets every deletion since.
- **The cursor** holds transaction ids (`channels.sync_xid`, set by the `channels_set_sync_xid` trigger), not
  times. Each pass ends with a floor at the oldest transaction still running when the pass began, so a
  long import that commits during a sync is sent next time. A row may come twice, never zero times.
- **`400 sync_reset`.** Sent for a cursor that won't decode, is over 200 characters, or was made before a
  `MEDIA_BASE_URL` or `CONTRACT_VERSION` change (the cursor's `v`). The app clears its table and syncs from
  scratch, about 45 KB gzipped. Changing either setting therefore costs every device one full sync.
- **304.** An up-to-date cursor that finds nothing comes back unchanged, so most devices hold the same cursor,
  share one cache entry, and get `304` on their next call. The tag reads only the `channels` dataset, so
  **every writer of a served column must bump it** (the admin writer, merges, the media rehoster, the
  LiveSoccerTV placeholders and the push dispatcher's frequency stamp do). A writer that didn't would leave
  devices on `304` and never send them the change.
- **A long-running writing transaction**, including a session left idle in a transaction, holds the floor
  down. Devices then get repeated rows and no `304` until it ends. Look for it with
  `SELECT pid, state, xact_start, left(query, 80) FROM pg_stat_activity WHERE backend_xid IS NOT NULL ORDER BY xact_start;`.

Check it from VPS-1, in the "Working on VPS-1" shell ([deploy-and-rollback.md](deploy-and-rollback.md#working-on-vps-1)).
`gzip` gives about the size the client downloads. The full sync, every page, with the cursor it ends on
(SC-001, D7 T033):

```bash
cursor=""; total=0
while :; do
  body=$(curl -fsS "http://127.0.0.1:8000/v1/channels/sync${cursor:+?cursor=$cursor}")
  total=$((total + $(printf '%s' "$body" | gzip -c | wc -c)))
  read -r more cursor < <(printf '%s' "$body" | python3 -c 'import json,sys; m=json.load(sys.stdin)["meta"]; print(str(m["more"]).lower(), m["next_cursor"])')
  [ "$more" = true ] || break
done
echo "full sync: $total bytes gzipped"; echo "cursor: $cursor"
```

Then, from that cursor:

```bash
curl -fsS "http://127.0.0.1:8000/v1/channels/sync?cursor=$cursor" | gzip -c | wc -c   # an empty delta: < 1 KB
```

For a one-change delta (< 5 KB), save the cursor first, then change one carriage. Use
[the test channel](../../specs/006-d06-notifications-and-live-center/quickstart.md#the-test-channel), never a
real one: create it in A8 on a satellite, then sync from the saved cursor. The page has 1 upsert; deleting
the test channel afterwards gives a delta with 1 deleted id.

### `/v1/search`

S14's one search over teams, competitions, channels, commentators and satellites
(`backend/app/services/search.py`, research R3).

- **Limits.** `q` is 2 to 64 characters once normalized (up to 256 as typed, since tashkeel doesn't count);
  outside that, empty, or only spaces or punctuation, the answer is `422 search_query_invalid`. 5 hits per
  type by default. `types` (a comma list of `team, competition, channel, commentator, satellite`) narrows the
  groups, and only with `types` may `limit` go up to 20; without it, a `limit` over 5 is a `422 validation_error`,
  as is an unknown type.
- **Matching.** Both sides go through `ar_normalize` (hamza forms, ى/ي, ة/ه, ؤ, tashkeel, tatweel, punctuation,
  Latin case). Exact, then prefix, then `word_similarity` at or above `WORD_SIMILARITY_THRESHOLD` (0.5),
  then id. Aliases count, so a merged duplicate's old name finds the survivor. Hidden channel names,
  placeholders, soft-deleted channels and other sports' teams and competitions are left out. Channels come
  once per name, naming one carriage.
- **The threshold** was tuned on D7: 0.5 still finds a one-letter typo in a name of 5 letters or more
  («الزملك» → الزمالك), and 0.4 let in names that only share letters («الاهلي» → الاتحاد). Raise it if
  fans see unrelated results; lower it if a typo finds nothing. Exact and prefix matches always come first.
- **Cache.** The key is the normalized `q` and the sorted `types`, so «الأهلي» and «الاهلي» share one entry and
  one `ETag`. It reads teams, competitions, channels, commentators and satellites, not `matches`.
- **Rate limit.** The same `/v1` buckets as every read; a cache hit still counts.

SC-003 is p95 under 150 ms cached and under 400 ms uncached (D7 T033). To time 20 of each on VPS-1: the first
call of each query is uncached (unless a fan searched the same text in the last 5 minutes), and the second is
cached. Of 20 times, the p95 is the 19th:

```bash
queries=(اهلي زمالك الزملك بيراميدز الاسماعيلي المصري الهلال النصر الاتحاد برشلونه ريال ليفربول مانشستر نايل عربسات يوتلسات قناه الكاس ابوظبي beIN)
for q in "${queries[@]}"; do
  for pass in uncached cached; do
    echo "$pass $(curl -s -o /dev/null -w '%{time_total}' -G --data-urlencode "q=$q" http://127.0.0.1:8000/v1/search)"
  done
done > /tmp/search-times.txt
for pass in uncached cached; do
  echo "$pass p95: $(awk -v p="$pass" '$1 == p {print $2}' /tmp/search-times.txt | sort -n | sed -n 19p) s"
done
```

The `api-public` log shows `cache_miss` then `cache_hit` for each query.

## The rate limits

A dependency on every public router only (`app/api/ratelimit.py`); the admin app has none. `/healthz` is exempt. The window is two fixed buckets, weighted across the minute boundary.

### Client IP

The bucket key is the **client's** address, not the proxy's: `client_ip()` (`app/auth/limits.py`) reads `X-Forwarded-For` only when the request's peer is in `TRUSTED_PROXIES`, then takes the right-most hop that isn't itself trusted, so a forged left-most hop is ignored. Anything else returns the peer.

| App | `TRUSTED_PROXIES` | Why |
| --- | --- | --- |
| `api-public` | `127.0.0.1,172.30.0.1` | Caddy runs with host networking and proxies to the published loopback port, so inside the container the peer is the Compose bridge gateway. B2 fixes that subnet (`172.30.0.0/24`, gateway `.1`). |
| `api-admin` | `10.8.0.1` (the default) | Its Caddy is on wg0; nothing else can reach port 8001. |

A comma list; each entry must parse as an IP or startup fails. Set it in VPS-1's `/srv/madar/.env` (B2's Compose passes it to `api-public`) and recreate. The symptom of a wrong value is one shared `rl:ip:` bucket for every client: no per-client limits and device registration capped for the whole internet at once.

The limiter also has an allowlist for the load-test window, `RATE_LIMIT_EXEMPT_IPS` (empty by default, exact IPs). Its procedure is in [load-testing.md](load-testing.md#2-open-the-window).

| Bucket | Key | Default |
| --- | --- | --- |
| Device, when `Authorization: Device <token>` belongs to a live device | `rl:d:<first 16 hex of sha256(token)>:<minute>` | 120 / min |
| Everything else, by trusted client IP | `rl:ip:<ip>:<minute>` | 600 / min |
| `POST /v1/devices`, per IP | `rl:reg:<ip>:<10-minute slot>` | 30 / 10 min |

Over a limit: `429` with `Retry-After: <s>` and the envelope `{"error": {"code": "rate_limited"}, "meta": {"retry_after_s": <s>}}`.

Why a token counts only when it is live: a client could otherwise send a fresh made-up token on every request and get a fresh bucket. `dv:<sha256(token)>` caches "this hash is a live device" for 10 minutes (60 s for an unknown one), filled from one indexed `devices.token_hash` lookup; `app/devices/service.py` deletes it on rotation and deletion, so a revoked token stops counting as valid at once. Redis down → every request is allowed (logged as `ratelimit_unavailable`).

The values are settings, not contract. To change one, edit VPS-1's `/srv/madar/.env` and recreate `api-public`:

```text
RATE_LIMIT_DEVICE_PER_MIN=120
RATE_LIMIT_IP_PER_MIN=600
RATE_LIMIT_REGISTER_PER_10MIN=30
```

### A CGNAT false positive

Many phones behind one carrier IP share the per-IP bucket only when they send **no valid device token**; the app sends its token on every `/v1` request once it has registered, so phones are counted apart. A false positive looks like this:

- a burst of `429 rate_limited` from a few IPs in the `api-public` log (`api_error request_id=… code=rate_limited`), with normal traffic between them;
- the client is an app build that has not registered yet (no token), or a script/proxy without one.

Raise `RATE_LIMIT_IP_PER_MIN` for that window (for example to 1200), recreate `api-public`, and watch. If it repeats every day at the same hour, look for a client that never registers: the fix is the client, not a higher limit. Do not remove the IP bucket: it is what stops a token-spraying client.
