# Admin screens, Lane A

Boards are in `madar-design/admin-react/SCREENS.md`: A5 Teams + merge tool, A11 Lists. Each is checked at 1440 and 1024 in both themes, with values from tokens only (`check-literals.sh`). Every new operation is registered in `api/http.ts` `responseSchemas`, every new error code is added to `ErrorCode` and `errorCopy` in `i18n/ar.ts`, and `If-Match` is passed as the existing editors do.

## Merge tool (A5 teams, A8 channels)

- **The table.** `TeamsPage` and `ChannelsPage` turn on `DataTable`'s `selectable` and `bulkActions`. The bulk bar shows «دمج» when 2 or more rows are selected (at most 11). It also replaces the "no merge tool" note in `TeamsPage.tsx:13` and `ar.ts:393`.
- **`MergeDialog`** in `features/merge/`, shared by both screens and parameterized by entity:
  1. **Survivor.** The selected rows as radio cards (logo, name, match count). The first selected is the default.
  2. **Preview.** It calls `…/merge/preview` and shows:
     - the counts;
     - the affected matches (date, teams, which side changes) in a virtualized list;
     - aliases to be added;
     - dropped external IDs;
     - conflicts. Each conflict lists its matches, and the next step stays disabled while any exist.
  3. **Confirm.** `ConfirmDialog` with the phrase «دمج», destructive. It sends `…/merge` with the preview's ETag.
- **Errors.**
  - On `409 edit_conflict`, the dialog says the data changed and reloads the preview.
  - On `merge_self_match` or `merge_not_duplicates`, it shows the Arabic copy and stays on the preview.
- **After.** The result shows the counts. The table's selection resets (`selectionResetKey`). The teams or channels queries and the matches queries are invalidated.
- **Channels.** The bulk «دمج» is disabled with a tooltip when the selected rows differ in satellite or kind. That's the same rule the server enforces.
- **Copy:** from the board; new strings go in `ar.ts`.

## A11 Lists (`/lists`)

- **Route:** `/lists` in `App.tsx`. The nav entry already exists (`navigation.ts:25`).
- **Two sections, as on the board:**
  - **Broadcaster presets.** A table with logo and name. Add (name + optional logo upload through the existing media upload) and rename in a small form (RHF + Zod), and delete with `ConfirmDialog` (no phrase, destructive). The writes send `If-Match` from the item's `version`.
  - **Hidden channel names.** The explanation «القنوات في هذه القائمة لا تظهر على أي مباراة», add (one name per entry, normalized server-side), and remove. It uses the existing hooks.
- **States:** empty for each section, loading skeleton, and error with retry.

## A12 Feeds

Not built (O8, 2026-11-10). The nav entry `feeds` (`navigation.ts:24`) is removed, and its `ComingSoon` route goes with it.

## A13 Sources (small change)

A source with `retired_at` shows «متوقف نهائيًا · <date>», no run or resume button, and no failing colour. Its health sparkline is hidden.

## Tests

- Vitest with MSW:
  - the merge flow (select → survivor → preview → phrase → done);
  - a conflict blocking;
  - a stale preview reloading;
  - channels with different satellites disabled;
  - A11 add, rename and delete for presets, and add and remove for hidden names;
  - a retired source card.
- Zod schemas for every new response (generated).
- A Playwright screenshot of A5 with the merge dialog, and of A11, at 1440 in both themes, attached to the PR.
