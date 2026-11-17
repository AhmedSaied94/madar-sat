# App screens and data, Lane M

Boards are in `madar-design/app-flutter/SCREENS.md`: S14 Search, S11.1–3 Broadcast rights, S11.4 Rights holder. Copy comes from PB and the boards, goes in ARB, and each new `error.code` maps to Arabic. Each screen is checked against its PNG in both themes at 1.0 and 1.3 text scale, RTL.

**Screen-reader labels** (constitution III, PB §13.8). Every composite row gets one Arabic label read as a whole, from ARB, with digits Western:
- an S14 result row: its type, name and subtitle, and whether it's followed (or in «أقماري»);
- its shortcut: the action it does («متابعة …» / «إلغاء متابعة …», «إضافة إلى أقماري» / «إزالة من أقماري»);
- an S11 holder row: name, the competitions shown, «+N», and the package count;
- an S11.4 carriage card: channel, satellite, frequency read as its parts, access and package;
- each `SportSwitcher` chip: the sport, its count, and whether it's selected.

## S14 Search (`/search`, replacing the `StubPage`)

- **Feature folder:** `features/search/` with `data/` (repository, recent store), `domain/` (grouping, highlight ranges), `presentation/`.
- **Entry points:**
  - S2's and S4's top bars already push `/search`;
  - `?q=` pre-fills the field.
- **Field:** `SearchField`, focused on open. It debounces 300 ms, and sends nothing under 2 characters after `normalizeSearch`.
- **Recent searches:**
  - shown while the field is empty, from `app_settings` `search.recent`, newest first, at most 10;
  - each row has a remove button, and there's a clear-all;
  - a query is saved when the user opens a result or submits.
- **Results:** groups in the order فرق · بطولات · قنوات · أقمار · معلقون. Each group is a `MadarListGroup`; empty groups are hidden.
  - **Highlight.** A row highlights the matched part: the app maps the normalized match back to display characters with `normalizeSearch`'s index map, which is a new pure function with tests.
  - **Taps:**
    - team → `/team/:id`
    - competition → `/competition/:id`
    - channel → `/channel/:id` (sheet)
    - satellite → `/satellites/:id`
    - commentator → `CommentatorSheet` ([research R12](../research.md#r12-commentator-rows-in-s14))
  - **Shortcut:** `FollowButton` for team, competition, channel, commentator (`followsRepositoryProvider.toggle`). For a satellite, an add/remove toggle on `satellites.my` with the board's icon.
- **States:**
  - first load: `Skeleton` rows;
  - empty: `EmptyState` «لا توجد نتائج لـ «…»» with the query as its own bidi island;
  - offline / error: `StatusBlock` with a retry; recent searches stay usable.
- **Caching:** results aren't stored in drift. They're an online feature, like `team_search_provider.dart`.

## S11 Broadcast rights (`/rights`, `/rights/:id`)

- **Feature folder:** `features/rights/`.
- **Entry points:**
  - a row «حقوق البث» in S16 More (`more_page.dart`);
  - S8's rights holder rows become tappable → `/rights/:id`.
- **S11.1:** `Segmented` «حسب القمر» / «حسب البطولة». The choice is kept in the URL (`?by=satellite|competition`).
- **S11.2:** the satellites list, from the cached `/v1/satellites`, with «أقماري» first. Choosing one lists holders from `GET /v1/rights-holders?satellite_id=`.
- **S11.3:** a searchable competition list (cached `/v1/competitions`, filtered locally with `normalizeSearch`). Choosing one lists holders `?competition_id=`.
- **Holder row:**
  - logo, name, the first 4 competitions + «+N» (from `competitions_count`);
  - the package count with the right Arabic form: 1 «باقة», 2 «باقتان», 3–10 «N باقات», 11+ «N باقة». The digits are Western and the count is its own island.
- **S11.4:**
  - header logo and name;
  - «حقوق البث»: competitions (up to 29, logo + name), each tap → S8;
  - «الترددات»: one card per carriage per satellite, with frequencies primary first as `FrequencyReadout` (dark, LTR), access and package.
- **Caching:** SWR documents `rights:list:<filter>` and `rights:<id>` (`DocumentKeys`), with `StaleHint` past freshness.

## S13 Sport switcher (S2)

- **Component:** `SportSwitcher`, built once under that name per `INDEX.md` (Chip family). It has every state in its README and a golden test.
- **Placement:** between the date title row and `FilterChipRow`, as on the board.
- **Shown only when** the day's `meta.sports` has a non-football sport with `count > 0`. Football is the default every launch, and the choice isn't persisted.
- **Effect:** choosing a sport re-reads the day with `sport=<s>`, using the window key `<day>|sport=<s>` ([data-model](../data-model.md#drift-app-schemaversion-4)). The day's sport with no matches shows S2's empty state.
- **Labels:** sport names in Arabic from PB; no emoji icons.

## Channel table (offline)

- **`ChannelSync`** in `features/frequencies/data/` ([research R11](../research.md#r11-the-apps-channel-table-and-s14-storage)):
  - runs at launch and on app resume, at most every 10 min, and never while another run is going;
  - each page is applied in one drift transaction (upserts, then deletes), then the cursor is saved;
  - `sync_reset` clears `Carriages` and the cursor and runs again, once per launch.
- **Readers:**
  - S5.2 reads `Carriages` by `satellite_id`, with the current category chips and search (local).
  - S6 keeps its network document; offline with no document, it shows the carriage from `Carriages` and same-name rows as other carriages, with `OfflineBanner`.
- **Budgets:** the first sync runs after the first screen renders (cached first screen < 1.5 s), and it never blocks S2.

## Tests (through `RTEST_HOST=flutter-tests rtest` only)

- Unit tests:
  - grouping and order;
  - the highlight index map;
  - recent searches (cap, dedupe, order);
  - package-count wording;
  - `ChannelSync` against a fake adapter: full, delta, reset, a repeated row, an interrupted page.
- Migration test v3 → v4.
- Widget tests:
  - S14 states;
  - S11 segments and navigation;
  - `SportSwitcher` hidden with football only;
  - S5.2 offline from `Carriages`.
- Golden tests: `SportSwitcher` and the S14 result row, RTL, both themes, 1.3×.
