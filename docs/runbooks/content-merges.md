# Content merges

Merging duplicate teams and duplicate channel carriages: one record survives, the duplicates' matches, follows, aliases and IDs move to it, and the duplicates go. Editors and admins can merge (spec 007 FR-033, FR-034). There is no undo in the app: the typed «دمج» is the guard, and the audit row keeps every ID for a manual recovery. Background: [research R6](../../specs/007-d07-sync-search-sources/research.md#r6-merges), [data-model "Merge"](../../specs/007-d07-sync-search-sources/data-model.md), [contract admin-api "Merges"](../../specs/007-d07-sync-search-sources/contracts/admin-api.md#merges-research-r6-data-model).

The merge runs in the admin API (`backend/app/services/admin/merge.py`), as one transaction: lock the rows, check the preview's version, move the references, write `merged_entities`, delete or soft-delete the duplicates, one `audit_log` row, then bump the datasets. Every section below that uses SQL runs in `psql` on VPS-1: in the "Working on VPS-1" shell ([deploy-and-rollback.md](deploy-and-rollback.md#working-on-vps-1)), `dc exec postgres psql -U madar -d madar`.

## When to merge

Merge when two rows are one real thing:

- **Teams:** the same club, created twice, usually by two importers spelling it differently («الاهلي المصري» and «الأهلي»). Same-named teams can be different clubs (there are three «الأهلي»), so compare the country and the matches first.
- **Channels:** the same carriage twice: one channel, on one satellite, of one kind. The same channel on another satellite is its other carriage, not a duplicate, and so is a platform row.

Don't merge:

- teams of different sports, or channels on different satellites or of different kinds: the server refuses them (`409 merge_not_duplicates`);
- two teams that meet in a match: the preview lists it as a conflict, and the merge stays off until A4 corrects that match (`409 merge_self_match`).

**Pick the survivor with care.** Its own fields don't change: its name, logo, country and, for a channel, its frequency win. Fix them in A5 or A8 after the merge if the duplicate's were better. When the rest is equal, keep the row with the most matches and follows.

## What moves

The survivor takes everything that pointed at a duplicate ([data-model "Merge: what moves"](../../specs/007-d07-sync-search-sources/data-model.md#merge-what-moves)).

| | Teams | Channels |
| --- | --- | --- |
| Matches | `matches.home_team_id` and `away_team_id` | `match_channels`. When the match already shows the survivor, its link stays, takes the duplicate's commentators where it had none, and is hidden if either was |
| Names | Each duplicate's aliases, plus its own name as a `manual` alias. Every importer, and the live poller through `resolve_team`, reads its own source's aliases first and then `manual` ones, so the old name resolves to the survivor from now on | The same, in `channel_aliases` |
| Other rows | `team_external_ids` (one per source: the survivor's own wins, the duplicate's is dropped and listed in the preview), `team_competitions` (added to the survivor's), `livesoccertv_teams` | `channel_frequency_changes` (the history joins the survivor's), `match_channel_changes` (a row the survivor already has for that match and direction is dropped) |
| Follows | A device that followed a duplicate follows the survivor; one that followed both keeps one follow | The same |
| Queued work | `unresolved_names` decided for a duplicate, and pending pushes addressed to its followers | The same |
| The duplicate | Deleted | Soft-deleted: the apps drop it on their next channel sync |

It also writes one `merged_entities` row per duplicate, so `/v1/teams/<old id>` and `/v1/channels/<old id>` answer with the survivor (`meta.merged_from`, following up to 5 merges), and a follow sent with an old id is stored as the survivor. It bumps `teams, matches` for a team merge and `channels, satellites, matches` for a channel merge, so every route that shows them changes its `ETag` at once ([response-cache-and-limits.md](response-cache-and-limits.md#the-response-cache)).

It sends no push, and it doesn't lock the moved matches' team fields, so importers can still correct them.

## What can't be undone

There is no undo in the app. [By hand](#undo-a-merge-by-hand), the audit row's diff brings back almost everything, except:

- **Follows.** Which devices followed a duplicate isn't recorded. They follow the survivor now, and stay on it after an undo.
- **Pending pushes** addressed to a duplicate's followers were readdressed to the survivor's. Once sent, they're sent.
- **Unresolved names** decided for a duplicate now point at the survivor, and which ones isn't recorded.
- **Dropped change-log rows:** the duplicate's `match_channel_changes` for a match and direction the survivor already had. The rest stay on the survivor.
- **A channel link joined into the survivor's** on the same match: the diff keeps both links' hidden flag and commentators, but not which importer brought the duplicate's. The undo restores it as an editor's link.
- **A team's `team_competitions`:** the survivor keeps the competitions it gained. `survivor_competition_ids` in the diff is its list before the merge, if one must go.
- **The merge's audit row.** `audit_log` can't be deleted, so A17 still shows the merge after an undo, which writes no audit row of its own. Note the undo, and why, where the owner tracks the incident.

## Through the screen (A5 and A8)

On `wg0`, open the admin ([admin-access.md](admin-access.md)) and pick **الفرق** (A5) or **القنوات** (A8) in the sidebar.

1. **Select the rows.** Tick the duplicates and the record that should stay, from 2 to 11 rows: one survivor and at most ten duplicates. The search ignores hamza and taa marbuta, so «الاهلي» finds every «الأهلي». The bar above the table shows **دمج** from two rows.
   - More than 11 rows: **دمج** is off, with «يُدمج 11 عنصراً على الأكثر» beside it.
   - Channels: **دمج** is off, with «تُدمج القنوات على القمر نفسه ومن النوع نفسه فقط», when the rows are on different satellites or one is a platform. The same channel on another satellite is its other carriage, not a duplicate; the server refuses it too (`merge_not_duplicates`).
2. **Pick the survivor** («اختر الفريق الباقي» / «اختر القناة الباقية»). The first row you ticked is chosen by default. Each card shows whether the record has a logo, and the country (teams) or the frequency (channels), to tell same-named records apart.
3. **Read the preview** («معاينة التأثير»). It counts what moves (matches, follows, aliases, external IDs; for channels, match links and frequency history), lists the matches whose side changes, the names that become aliases, and the external IDs that are dropped because the survivor already has one from that source. Nothing is written yet.
   - A **conflict** («لا يمكن الدمج قبل حل هذا») is a match that would face the survivor against itself. The merge stays off until that match is corrected in A4; then close the tool and press **دمج** again, which reads a new preview.
   - A refused preview shows its reason instead of the counts: «القنوات على أقمار مختلفة أو من أنواع مختلفة» or «الفرق من رياضات مختلفة» (`merge_not_duplicates`), or «أحد العناصر المحددة غير موجود أو دُمج من قبل» (`merge_entity_not_found`; reload the table).
4. **Type «دمج»** in step 3 and press **دمج ونقل N مباريات**. The commit carries the preview's version.
   - «تغيّرت البيانات منذ المعاينة…»: someone edited one of the records after the preview. The preview is read again; check it and type «دمج» again.
   - «أحد العناصر المحددة غير موجود أو دُمج من قبل»: another editor merged or deleted one of them. Reload the table.
5. **Done** («تم الدمج») shows the counts. The table's selection clears and the lists and matches are read again. Duplicate teams are deleted; duplicate channels are hidden (soft-deleted), and the app removes them on its next channel sync.

The merge sends no push, and it doesn't lock the moved matches' team fields, so importers can still correct them ([plan, Complexity Tracking](../../specs/007-d07-sync-search-sources/plan.md#complexity-tracking)).

**Finding a merge afterwards:** **سجل التغييرات** (A17, admins) filtered by **فريق** or **قناة** shows one entry per merge on the survivor, with the merged IDs and the counts in its diff. A2's «آخر التغييرات» reads it as «… دمج فريق».

## Find a merge in the database

A17 shows each merge (above). In `psql`, the last merges, and where an old id went:

```sql
SELECT id, created_at, admin_user_id, entity, entity_id AS survivor_id, diff->'merged_ids' AS merged_ids, diff->'counts' AS counts
  FROM audit_log WHERE action = 'merge' ORDER BY id DESC LIMIT 20;
SELECT * FROM merged_entities WHERE old_id = 812 OR survivor_id = 812;   -- 812: the id you're asking about
```

`merged_entities` has one row per duplicate: `entity` (`team` or `channel`), `old_id`, `survivor_id`, `merged_by` (the admin) and `merged_at`. A survivor can be merged later itself; the public API follows up to 5 such hops.

The audit row's `diff` holds what the undo needs:

| Key | Holds |
| --- | --- |
| `merged_ids`, `counts` | The duplicates, and the preview's counts |
| `duplicates` | Each duplicate's stored row as it was, by `id`; a team's also has `competition_ids` |
| `matches.<dup>.home`, `.away` | Teams: the match ids moved, per side |
| `external_ids.moved`, `.dropped` | Teams: `{source, external_id, from}`, where `from` is the duplicate |
| `survivor_competition_ids` | Teams: the survivor's competitions before the merge |
| `links.<dup>.moved`, `.joined` | Channels: the match ids whose link moved, and the links joined into the survivor's (`match_id`, `survivor_before`, `duplicate`) |
| `moved_rows.<dup>` | Teams: `livesoccertv_teams` ids and `aliases` (`[source, alias_norm, competition_norm]`). Channels: `frequency_changes` ids and `aliases` (`[source, alias_norm]`) |
| `aliases_added` | The duplicates' names added as `manual` aliases of the survivor |

## Undo a merge by hand

Only for a merge that was wrong, with the owner's go-ahead: it changes production's data outside the admin, and writes no audit row. Undo one duplicate at a time, in one transaction, and read each statement's row count against the diff before the `COMMIT`. If a count is off, `ROLLBACK` and look again.

First check the survivor wasn't merged again since (`SELECT * FROM merged_entities WHERE old_id = <survivor>` returns nothing). If it was, undo that later merge first.

In `psql`, set the merge's audit row and the duplicate to bring back:

```sql
\set audit 4711
\set dup 812
SELECT entity_id AS survivor FROM audit_log WHERE id = :audit AND action = 'merge' \gset
\echo survivor :survivor
```

### Undo a team

```sql
BEGIN;
-- the team as it was, with its id
INSERT INTO teams (id, legacy_id, sport, name, country, logo_asset_id, stadium, primary_competition_id)
OVERRIDING SYSTEM VALUE
SELECT t.id, t.legacy_id, t.sport, t.name, t.country, t.logo_asset_id, t.stadium, t.primary_competition_id
  FROM audit_log, jsonb_array_elements(diff->'duplicates') d, jsonb_populate_record(NULL::teams, d) t
 WHERE audit_log.id = :audit AND t.id = :dup;
INSERT INTO team_competitions (team_id, competition_id)
SELECT :dup, c::bigint
  FROM audit_log, jsonb_array_elements(diff->'duplicates') d, jsonb_array_elements_text(d->'competition_ids') c
 WHERE audit_log.id = :audit AND (d->>'id')::bigint = :dup
ON CONFLICT DO NOTHING;
-- its matches, where an editor hasn't changed the side since
UPDATE matches SET home_team_id = :dup
 WHERE home_team_id = :survivor
   AND id IN (SELECT jsonb_array_elements_text(diff->'matches'->:'dup'->'home')::bigint FROM audit_log WHERE id = :audit);
UPDATE matches SET away_team_id = :dup
 WHERE away_team_id = :survivor
   AND id IN (SELECT jsonb_array_elements_text(diff->'matches'->:'dup'->'away')::bigint FROM audit_log WHERE id = :audit);
-- its external ids, moved and dropped
UPDATE team_external_ids SET team_id = :dup
 WHERE (source, external_id) IN (
   SELECT e->>'source', e->>'external_id' FROM audit_log, jsonb_array_elements(diff->'external_ids'->'moved') e
    WHERE audit_log.id = :audit AND (e->>'from')::bigint = :dup);
INSERT INTO team_external_ids (source, external_id, team_id)
SELECT e->>'source', e->>'external_id', :dup FROM audit_log, jsonb_array_elements(diff->'external_ids'->'dropped') e
 WHERE audit_log.id = :audit AND (e->>'from')::bigint = :dup
ON CONFLICT DO NOTHING;
-- LiveSoccerTV's rows and its aliases; then the alias the merge added
UPDATE livesoccertv_teams SET team_id = :dup
 WHERE id IN (SELECT jsonb_array_elements_text(diff->'moved_rows'->:'dup'->'livesoccertv_teams')::bigint FROM audit_log WHERE id = :audit);
UPDATE team_aliases SET team_id = :dup
 WHERE (source, alias_norm, competition_norm) IN (
   SELECT a->>0, a->>1, a->>2 FROM audit_log, jsonb_array_elements(diff->'moved_rows'->:'dup'->'aliases') a
    WHERE audit_log.id = :audit);
DELETE FROM team_aliases
 WHERE source = 'manual' AND competition_norm = '' AND team_id = :survivor
   AND alias_norm = (SELECT name_norm FROM teams WHERE id = :dup)
   AND alias_norm IN (SELECT jsonb_array_elements_text(diff->'aliases_added') FROM audit_log WHERE id = :audit);
-- its old id stops answering with the survivor; then the datasets, last
DELETE FROM merged_entities WHERE entity = 'team' AND old_id = :dup;
UPDATE dataset_versions SET version = version + 1 WHERE name IN ('teams', 'matches');
COMMIT;
```

### Undo a channel

```sql
BEGIN;
-- the channel comes back, and the apps get it on their next sync
UPDATE channels SET deleted_at = NULL WHERE id = :dup AND deleted_at IS NOT NULL;
-- its links: those that moved, then those joined into the survivor's on the same match
UPDATE match_channels SET channel_id = :dup
 WHERE channel_id = :survivor
   AND match_id IN (SELECT jsonb_array_elements_text(diff->'links'->:'dup'->'moved')::bigint FROM audit_log WHERE id = :audit);
INSERT INTO match_channels (match_id, channel_id, source, is_hidden, commentator_id, commentator2_id)
SELECT (j->>'match_id')::bigint, :dup, 'manual', (j->'duplicate'->>'is_hidden')::boolean,
       (j->'duplicate'->>'commentator_id')::bigint, (j->'duplicate'->>'commentator2_id')::bigint
  FROM audit_log, jsonb_array_elements(diff->'links'->:'dup'->'joined') j
 WHERE audit_log.id = :audit
ON CONFLICT DO NOTHING;
UPDATE match_channels m
   SET is_hidden = (j->'survivor_before'->>'is_hidden')::boolean,
       commentator_id = (j->'survivor_before'->>'commentator_id')::bigint,
       commentator2_id = (j->'survivor_before'->>'commentator2_id')::bigint
  FROM audit_log, jsonb_array_elements(diff->'links'->:'dup'->'joined') j
 WHERE audit_log.id = :audit AND m.channel_id = :survivor AND m.match_id = (j->>'match_id')::bigint;
-- its frequency history and its aliases; then the alias the merge added
UPDATE channel_frequency_changes SET channel_id = :dup
 WHERE id IN (SELECT jsonb_array_elements_text(diff->'moved_rows'->:'dup'->'frequency_changes')::bigint FROM audit_log WHERE id = :audit);
UPDATE channel_aliases SET channel_id = :dup
 WHERE (source, alias_norm) IN (
   SELECT a->>0, a->>1 FROM audit_log, jsonb_array_elements(diff->'moved_rows'->:'dup'->'aliases') a
    WHERE audit_log.id = :audit);
DELETE FROM channel_aliases
 WHERE source = 'manual' AND channel_id = :survivor
   AND alias_norm = (SELECT name_norm FROM channels WHERE id = :dup)
   AND alias_norm IN (SELECT jsonb_array_elements_text(diff->'aliases_added') FROM audit_log WHERE id = :audit);
-- its old id stops answering with the survivor; then the datasets, last
DELETE FROM merged_entities WHERE entity = 'channel' AND old_id = :dup;
UPDATE dataset_versions SET version = version + 1 WHERE name IN ('channels', 'satellites', 'matches');
COMMIT;
```

### Check

- `curl -fsS http://127.0.0.1:8000/v1/teams/<dup>` (or `/v1/channels/<dup>`) on VPS-1 answers with the duplicate's own name, and no `meta.merged_from`.
- A5 or A8 lists both rows again, and the matches in `matches.<dup>` (or `links.<dup>`) show the duplicate.
- The follows stay on the survivor ([above](#what-cant-be-undone)).
