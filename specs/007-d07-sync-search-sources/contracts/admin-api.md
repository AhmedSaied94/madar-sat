# Admin API changes (`/admin/api`), Lane B1

Mounted only on `app.admin:app` (`wg0`). Every route carries `require_editor` unless stated. Every write goes through `writer.py` or, for merges, its multi-row twin: lock, check `If-Match`, apply, audit, bump datasets last, commit.

## Merges ([research R6](../research.md#r6-merges), [data-model](../data-model.md#merge-what-moves))

### `POST /teams/merge/preview` and `POST /channels/merge/preview`

Read-only. It doesn't lock and doesn't write.

```jsonc
// request
{ "survivor_id": 101, "duplicate_ids": [933, 1402] }        // 1–10 duplicates, survivor not among them
// response data
{ "survivor": {"id": 101, "name": "الأهلي", "logo": "…"},
  "duplicates": [{"id": 933, "name": "الاهلي المصري", "logo": null}],
  "matches": [{"id": 48213, "kickoff_at": "…", "home": "…", "away": "…", "side": "home"}],   // capped at 200, total in counts
  "counts": {"matches": 14, "follows": 37, "aliases_added": 2, "external_ids_moved": 3, "external_ids_dropped": 1,
             "links": 0, "frequency_changes": 0},                 // channel previews fill links and frequency_changes
  "dropped_external_ids": [{"source": "ysscores", "external_id": "…"}],
  "conflicts": [{"code": "merge_self_match", "match_id": 50110}] }
```

- The response `ETag` is the `merge_etag`, computed over every entity's version. The commit must send it.
- With conflicts present (a `merge_self_match`, which the editor resolves by fixing the match), the preview still returns `200`. The commit refuses.
- A request that can't be previewed at all is refused the same way on preview and commit: `404 merge_entity_not_found` and `409 merge_not_duplicates` (table below).

### `POST /teams/merge` and `POST /channels/merge`

- Same body, plus `If-Match: <merge_etag>`.
- `200` returns `{ survivor_id, merged_ids, counts }`. It writes one `audit_log` row (`action='merge'`, `entity='teams'|'channels'`, `entity_id=survivor_id`, diff `{merged_ids, counts}`). It queues no outbox row.

| Status / code | When |
|---|---|
| `428 precondition_required` | No `If-Match` |
| `409 edit_conflict` + `meta.stale_ids` | An entity changed since the preview |
| `409 merge_self_match` + `meta.match_ids` | A match would face the survivor against itself. Commit only: the preview lists it in `conflicts` |
| `409 merge_not_duplicates` | Channels: different `kind` or `satellite_id`. Teams: different `sport` (FR-034). Preview and commit |
| `404 merge_entity_not_found` + `meta.ids` | An ID is missing, soft-deleted or already merged. Preview and commit |
| `422 validation_error` | Survivor among the duplicates, a duplicate listed twice, more than 10, or none. Preview and commit |

## Broadcaster presets ([research R7](../research.md#r7-lists-for-a11))

| Route | Body | Notes |
|---|---|---|
| `GET /broadcast-presets` | | Existing. Each item now carries its `ETag` value as `version` |
| `POST /broadcast-presets` | `{ name: Name120, logo_asset_id?: int }` | `201`; `409 already_exists` |
| `PATCH /broadcast-presets/{id}` | `{ name?, logo_asset_id? }` + `If-Match` | `404 broadcast_preset_not_found` |
| `DELETE /broadcast-presets/{id}` | `If-Match` | `200` with `data: null`, like every other admin `DELETE` |

Each write audits and bumps `broadcast_presets, matches`.

Hidden channel names are unchanged (`GET`, `POST`, `DELETE /{name}`).

## Sources

- `SourceItem` gains `retired_at: datetime | null`.
- `POST /sources/{name}/run` and `/resume` refuse a retired source with `409 source_retired`.
- Retiring has no admin route: it's the CLI `retire-source` / `unretire-source` (B1, `app/cli.py`), run by the owner.

## Error codes added

`merge_self_match`, `merge_not_duplicates`, `merge_entity_not_found`, `broadcast_preset_not_found`, `source_retired` (admin); `sync_reset`, `search_query_invalid` (public). Lane A and Lane M map each one to Arabic copy.
