# Content merges

Merging duplicate teams and duplicate channel carriages: one record survives, the duplicates' matches, follows, aliases and IDs move to it, and the duplicates go. Editors and admins can merge (spec 007 FR-033, FR-034). There is no undo in the app: the typed «دمج» is the guard, and the audit row keeps every ID for a manual recovery. Background: [research R6](../../specs/007-d07-sync-search-sources/research.md#r6-merges), [data-model "Merge"](../../specs/007-d07-sync-search-sources/data-model.md), [contract admin-api "Merges"](../../specs/007-d07-sync-search-sources/contracts/admin-api.md#merges-research-r6-data-model).

When to merge, what moves for each entity, what can't be undone and the manual recovery from `merged_entities` are added by Lane B1 (T031).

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
