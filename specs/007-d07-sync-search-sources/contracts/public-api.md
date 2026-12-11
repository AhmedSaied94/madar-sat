# Public API changes (`/v1`), Lane B1

All changes are additive. `oasdiff` must report nothing breaking against `contract-v1`. Every route keeps the envelope, an `ETag`, `If-None-Match` → `304`, and the router's `rate_limit` dependency.

## `GET /v1/channels/sync?cursor`

Satellite carriages by delta ([research R1, R2](../research.md#r1-the-sync-cursor)).

| | |
|---|---|
| Query | `cursor` (optional, opaque, ≤ 200 chars) |
| `data` | `{ "upserts": SyncCarriage[], "deleted_ids": int[], "reset": false }` |
| `meta` | `{ "next_cursor": string, "more": bool }`. `more: true` means call again now with `next_cursor`. `more: false` means up to date: store `next_cursor`. An up-to-date cursor with nothing new comes back unchanged, so the client's next call with it and its `ETag` can be a `304` ([R1](../research.md#r1-the-sync-cursor)) |
| Rows | Every live, non-placeholder row with a `satellite_id`: `kind` `satellite` and `terrestrial`, as `/v1/satellites/{id}/channels` lists them (T005). A terrestrial row has `frequency: null` and a `frequency_note`. Platforms are never upserts |
| Page size | ≤ 500 upserts + deleted IDs together |
| Errors | `400 sync_reset` when the cursor won't decode or its `v` is old. The client clears its table and syncs with no cursor |
| Cache | Route id `channels_sync`, TTL 300 s, datasets `channels`, key includes `cursor` |
| Order | Strict `(sync_xid, id)` inside a floor; a row may repeat across syncs, never be skipped |

`SyncCarriage`:

```jsonc
{ "id": 5512, "name": "beIN SPORTS 1 HD", "display_name": "beIN SPORTS 1", "logo": "https://media…/c/1a.webp",
  "category": "sports", "satellite_id": 2,
  "frequency": {"mhz": 11843, "pol": "H", "sr": 27500}, "frequency_note": null,
  "access": "encrypted", "provider": "beIN", "package": null, "beam": "wide", "country": null,
  "frequency_changed_at": "2026-10-20T09:00:00Z" }
```

Size targets: an empty delta < 1 KB, one changed carriage < 5 KB gzipped (SC-001), the first full sync about 45 KB gzipped over 2 pages.

## `GET /v1/search?q&types&limit`

| | |
|---|---|
| Query | `q` (required, 2–64 chars after `ar_normalize`); `types` (optional, comma list of `team, competition, channel, commentator, satellite`); `limit` (1–20; default 5 per type, max 5 without `types`) |
| `data` | `{ "teams": SearchHit[], "competitions": SearchHit[], "channels": SearchHit[], "commentators": SearchHit[], "satellites": SearchHit[] }`. Every key is present; empty arrays for types not asked |
| `SearchHit` | `{ "id", "name", "logo": string\|null, "subtitle": string\|null }`. Subtitle: a team's main competition; a channel's satellite `name_ar` (or country for a platform); a satellite's `name_en`; null otherwise. Channel hits name the representative carriage `id` |
| Order | Exact, then prefix, then `word_similarity` desc, then id |
| Excluded | Hidden channel names, placeholders, soft-deleted, merged duplicates (found through their alias, returned as the survivor), other-sport competitions |
| Errors | `422 search_query_invalid` (too short, too long or empty after normalizing, or over 256 characters as typed); `422 validation_error` for a missing `q`, a bad `types` or `limit` |
| Cache | Route id `search`, TTL 300 s, datasets teams, competitions, channels, commentators, satellites; key built from the normalized `q` |

## `GET /v1/rights-holders` and `/{id}` (additive)

- `RightsHolder` gains `competitions_preview: NamedRef[]` (≤ 4, with `logo`), `competitions_count: int`, `package_count: int`.
- `RightsHolderDetail.carriages[]` gains `package: string | null`.
- The filters (`satellite_id`, `competition_id`) are unchanged.

## `GET /v1/matches` (additive)

- `meta.sports: [{ "sport": Sport, "count": int }]`: every sport with matches in `from…to`, whatever `sport` is set to. Football is listed even at 0.
- A missing `sport` still means football (spec 006 FR-022).

## Merged IDs

- `GET /v1/teams/{id}` and `GET /v1/channels/{id}`: when `id` is a merged duplicate, `200` with the survivor's body and `meta.merged_from: <id>`. Chains are followed up to 5 hops. A missing, unmerged ID stays `404 team_not_found` / `channel_not_found`.
- `PUT /v1/devices/me/follows`: merged IDs are mapped to survivors before storing, and the response (`FollowSet`, unchanged shape) is the stored set. The app writes it back.

## Cache review fixes ([research R10](../research.md#r10-the-cache-review-fr-032))

- `/v1/commentators/{id}`: route id `commentator` → `commentator_detail`, so it's stored.
- `competition_detail`: add datasets `commentators`, `satellites`. `channel`: add `commentators`.
