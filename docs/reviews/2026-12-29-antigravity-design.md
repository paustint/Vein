# Vein Redesign — macOS Design Critique

Critique of the redesigned screenshots in `shots/` (`connect.png`, `table.png`, `query.png`, `palette.png`, `filter.png`, `structure.png`, `pending.png`, `review.png`, `columns.png`, `record.png`, `log.png`, `more.png`, `connection.png`) against `docs/spec/DESIGN.md` and macOS design standards. Ranked highest impact first (15 items).

---

### 1. Connect form sits left-aligned in a 368 px void, and invisible hover buttons truncate saved connections 72 px early
- **Seen in:** `shots/connect.png`
- **Where:** `pkg/app/draw_connect.blood:96-114, 128-131, 217-227`, `pkg/app/look.blood:117`
- **Critique:** On a `1280 px` window (`1280 − 320 = 960 px` right pane), the `560 px` form (`FORM_W`) and bottom action bar sit pinned `32 px` from the divider, leaving `368 px` of dead `#101012` canvas on the right despite the scroll container being named `"center"`. In the left list (`320 px`), every saved card reserves `72 px` (`3 × 24 px`) for `reveal` icon buttons (`opacity: 0.0005`), slicing `"Warehouse repli…"` and `"app@staging-db.example.co…"` `72 px` short even when nothing is hovered.
- **Concrete fix:** Center the `560 px` column and footer (`align: .Center` / `justify: .Center`, `pad: xy(32.0, 26.0)`), or widen `FORM_W` to `640 px` centered. Overlay `tools` inside a `v.stack` at the right edge of `saved_card` (with a small fade/bg on hover) so unhovered names and hosts use the full `~270 px` width.

### 2. `Review changes` clips SQL horizontally with no scrollbar and calls character width `"139 columns"`
- **Seen in:** `shots/review.png`
- **Where:** `pkg/app/draw_dialog.blood:348-375`
- **Critique:** The metadata line reads `"2 statements · 2 lines · 139 columns"` — in a Postgres client reviewing a 5-column table, `"139 columns"` reads like a bug (it means character columns). Inside the `720 px` sheet, the `UPDATE` statement clips silently at `tableoid = '163…` with the `xmin` guard and `returning 1;` completely off-screen, no horizontal scrollbar, no syntax highlighting, and no scroll affordance.
- **Concrete fix:** Replace `"139 columns"` with `"139 chars wide"` (or omit width when unwrapped), soft-wrap SQL statements or draw `grid.horizontal_bar` / `grid.vertical_bar` on the viewer well, and reuse `app.highlight()` so SQL in `Review` and `Confirm` has the same syntax tokens (`#EFA2AF`, `#B5C9AF`, `#DCC39F`) as the editor.

### 3. Scrollbar tracks punch a 10 × 30 px notch out of the table header and carve a dark `#101012` stripe into the `#161618` sidebar
- **Seen in:** `shots/table.png`, `shots/query.png`, `shots/filter.png`, `shots/pending.png`, `shots/more.png`
- **Where:** `pkg/grid/scrollbar.blood:29-36`, `pkg/grid/draw.blood:135-234`, `pkg/app/draw_side.blood:295-303`
- **Critique:** `grid.vertical_bar` hardcodes `theme.CANVAS` (`#101012`) for both the track and the `lead` spacer. In the table grid, `vbar` sits beside `cells`, so its `30 px` `HEADER_H` spacer punches a visible `10 × 30 px` black notch out of the top-right corner of the `#212125` raised header bar. In the sidebar, the `#101012` track cuts a dark vertical groove down the `#161618` sidebar surface.
- **Concrete fix:** Pass a track background color to `vertical_bar` (`theme.SIDEBAR` in the sidebar, `theme.CANVAS` in the grid) and paint the grid's top-right `10 × 30 px` corner cell with `theme.RAISED` plus the `1 px` `theme.HEADER_RULE` bottom rule (or make `vbar` overlay the grid body below `header`).

### 4. Query editor/results split is fixed at 38% of window height with no draggable handle
- **Seen in:** `shots/query.png`
- **Where:** `pkg/app/draw_table.blood:294-309`
- **Critique:** `editor_h` is locked to `v.vp().h * 0.38` (`~311 px` on `820 px`), leaving ~180 px of empty black space below a 5-line query while showing only 11 of 50 result rows — with no divider grip or resize cursor (`DESIGN.md`: *"a draggable split"*). The SQL editor also has no vertical/horizontal scrollbars (`pkg/editor/view.blood:237-262`) and no hairline separating line numbers from SQL text.
- **Concrete fix:** Store a per-tab `split: f32` (default `0.38`, clamped `0.18..0.75`), render a `5 px` hit-target handle over `results_rule` with `PointerCursor.ResizeNS` and a subtle centered `32 × 3 px` pill on hover, and add a `1 px` `GRID_RULE` divider after the editor's line-number gutter plus overlay scrollbars.

### 5. `Structure` view keeps dead `Filter`, `+ Row`, and `Columns` buttons in the toolbar and wastes a second 40 px bar on `Copy DDL`
- **Seen in:** `shots/structure.png`
- **Where:** `pkg/app/draw_table.blood:9-23, 166-199`
- **Critique:** Switching to `Structure` leaves `Filter`, `+ Row`, and `Columns` enabled in the top toolbar even though none of them apply to `Structure`, then stacks a second `40 px` strip (`structure_bar`) solely for `Copy DDL` (`80 px` of chrome for one button). Non-key columns use a `.Minus` icon (`—`) that looks like a delete/collapse mark, and `INDEXES` / `CONSTRAINTS` definitions start at `220 px` while `COLUMNS` attributes start at `430 px`, breaking vertical scan alignment.
- **Concrete fix:** Hide `Filter`, `+ Row`, and `Columns` when `t.show_structure` is true and place **Copy DDL** directly on the right side of the main `40 px` toolbar; drop `structure_bar`; replace `.Minus` on non-key columns with an empty `13 px` spacer so the gold key icon on `id` stands alone; align `INDEXES` / `CONSTRAINTS` definitions to the same `220 px` / `430 px` column grid.

### 6. Status bar mixes read-only text (`Idle`) and clickable controls (`Begin`, `Auto commit`) in identical flat muted ink, and sidebar rows clip in half at the bottom
- **Seen in:** `shots/table.png`, `shots/query.png`
- **Where:** `pkg/app/draw_status.blood:41-55`, `pkg/app/draw_side.blood:295-303`
- **Critique:** At the bottom right of `table.png`, `Idle  Begin  Auto commit` renders in the same flat `MUTED` (`#A4A1A8`) ink with no borders, no dividers, and no `▾` chevron on `Auto commit` (`DESIGN.md`: `Auto commit ▾`), making static status indistinguishable from clickable controls. Meanwhile, the left sidebar runs all the way to the window bottom with no `30 px` footer (`DESIGN.md`: `connected`), slicing `> tenant_002` horizontally in half right next to the status bar's horizontal rule.
- **Concrete fix:** Add a `30 px` sidebar footer (`connected` / `disconnected` + top `1 px` `SEPARATOR` rule) so the bottom rule runs seamlessly across the whole window and sidebar rows clip cleanly above it. In `transaction_controls`, separate `Idle` from `Begin` with a `12 px` vertical `SEPARATOR` rule, style `Begin` as `l.outline` (or `l.ghost` with `SECONDARY` ink), and add a `12 px` `.ChevronDown` icon to `Auto commit` / `Manual commit`.

### 7. Floating menus overlap their toolbar borders by 2 px, misalign headers with manual spaces, and dropdowns lack click-outside dismissal
- **Seen in:** `shots/connection.png`, `shots/more.png`, `shots/filter.png`
- **Where:** `pkg/app/draw.blood:253-267`, `pkg/app/draw_connect.blood:121-125, 171-183`, `pkg/app/draw_table.blood:51-62, 121-143`
- **Critique:**
  - `Connection` (`top = TITLE_H - 2.0`) and `•••` (`top = ... - 2.0`) ride `2 px` up over the toolbar's bottom border instead of hanging `4 px` below it.
  - In `connection.png`, `"  postgres@127.0.0.1:54329/bigcat"` uses two literal leading spaces (`draw.blood:267`), leaving it misaligned with both the `13 px` icon edge and `35 px` text edge below.
  - In `filter.png`, `column_menu` (`hanging()` at `h: .Fixed(0.0)`) butts directly against the `"id"` dropdown with `0 px` gap, and neither filter dropdowns nor Connect's `SSL mode`/`Environment` dropdowns have a transparent click-outside backdrop (unlike `bar_menu`).
- **Concrete fix:** Offset `bar_menu` `top` by `+4.0` (not `-2.0`) and give `hanging()` a `4 px` top spacer plus a window-level click-outside backdrop (moving filter/form dropdowns onto the same overlay layer as `bar_menu`). Give the connection menu header `pad: ui.Insets.xy(10.0, 4.0)` with no leading spaces.

### 8. Command palette (`⌘P`) has no backdrop dimming, clips over the active tab, and hides its schema shortcuts and scrollbar
- **Seen in:** `shots/palette.png`
- **Where:** `pkg/app/draw.blood:192-238`
- **Critique:** Positioned at `TITLE_H + 6.0` (`44 px`) with `blocks_input: false` and no scrim, the palette slices straight through `tenant_001.t01` and `Data Structure` (leaving `"tenant"` and `"Data S"` peeking out the left side), doesn't close when clicking outside, shows no focus ring on its `"t0"` input, has no scrollbar/count for 100 matches, and never hints that `⌘↩` pins and `⌘⌫` hides schema items.
- **Concrete fix:** Move the palette down to `64 px` (matching `sheet`) over a subtle `0.35` dimmed click-to-dismiss scrim, focus-ring the search field (`ACCENT` `1 px`), add `grid.vertical_bar` when `items.len() > 14`, and add a `26 px` muted footer strip (`↑↓ move · ↩ open · ⌘↩ pin · ⌘⌫ hide · ⎋ close`).

### 9. Grid visual geometry: row rules end mid-canvas, PK key icon floats away from right-aligned `id`, corner `#` is blank, and cell baselines drift
- **Seen in:** `shots/table.png`, `shots/pending.png`, `shots/query.png`
- **Where:** `pkg/grid/draw.blood:93-106, 152-177`
- **Critique:**
  - Horizontal row rules (`draw.blood:177`) stop at `used`, creating a floating grid box on the left half of the `#101012` canvas while the header bar spans full width.
  - Because `id` is right-aligned (`head_right`) while its `18 px` key icon container (`key$col`) sits at the left edge of the column, `[ 🔑      id ]` looks visually detached.
  - Gutter row numbers (`y = 6.5`, `11 pt`) and data cells (`y = 0.0`, `13 pt`) sit on mismatched vertical baselines, and the gutter corner (`draw.blood:160`) is blank instead of `#` (`DESIGN.md:10`).
  - In `pending.png`, `name` auto-sized to `73 px` from `"row 1"`, immediately clipping `"Edited here"` to `"Edited…"`.
- **Concrete fix:** Extend row rules across `win.w + OVERDRAW` (or add a filler column); place the key icon inline immediately before right-aligned header text (`justify: .End` on a combined row); put `#` in the gutter corner; align `11 pt` gutter numbers and `13 pt` cell text on a shared baseline (`y = 5.5` / `y = 4.5`); bump `MIN_COL_W` for text columns to `110 px`.

### 10. Sidebar top rhythm clashes with the tab bar (`44 px` vs `36 px`), and borderless `Filter schemas` reads as static text
- **Seen in:** `shots/table.png`, `shots/query.png`
- **Where:** `pkg/app/draw_side.blood:260-292`, `pkg/theme/theme.blood:47`
- **Critique:** The `Database | Queries` switch container is `44 px` tall (`pad: xy(10.0, 8.0)`), offsetting its bottom edge by `8 px` from the `36 px` tab bar rule right across the vertical divider. Below `Search tables`, `"Filter schemas"` uses a transparent borderless style (`draw_side.blood:281`) next to `"SCHEMAS"`, so at rest it looks like a muted subtitle rather than an input, and leaves only ~100 px for typing.
- **Concrete fix:** Size `switch` to `theme.TABS_H` (`36.0`, `pad: xy(10.0, 4.0)`) and add a matching `1 px` bottom rule so the tab bar and sidebar switch lock onto the same horizontal axis. Give `Filter schemas` a faint `1 px` `#242428` border and magnifying-glass/filter micro-icon (or merge it into a single search field with a `Schemas` filter pill per `DESIGN.md`).

### 11. `Columns` opens as a centered dimmed modal instead of an anchored popover, mixes icon metaphors, and hijacks `⌘⌫` inside a text field
- **Seen in:** `shots/columns.png`
- **Where:** `pkg/app/draw_dialog.blood:131-148`, `pkg/app/draw.blood:171-186`
- **Critique:** Clicking `Columns` on the far right of the toolbar dims the entire window and drops a `420 px` modal over the middle of the table — hiding the very columns the user is toggling. Visible columns show a pink checkmark (`#FF788B`) while hidden columns switch to a grey crossed-out eye (`EyeOff`), mixing two metaphors, and `⌘⌫` inside `"Find a column"` collides with macOS's standard "delete to start of line" shortcut.
- **Concrete fix:** Anchor `Columns` as a `280 px` popover directly under the toolbar's `Columns` button (no dark scrim) so toggles update the live table beside it; use consistent checkboxes (`app.check`) or `Eye`/`EyeOff` icons; bind `Space` (when list focused) or `⌘↩` instead of `⌘⌫`.

### 12. Chrome micro-inconsistencies: `Run all` has lighter weight than `Format`/`Explain`, dirty tab dot crowds `×`, and Connect's title `"Vein"` is tiny muted 11 px
- **Seen in:** `shots/query.png`, `shots/pending.png`, `shots/connect.png`
- **Where:** `pkg/app/draw_table.blood:283-287`, `pkg/app/draw.blood:116, 415-421`, `pkg/app/look.blood:166`
- **Critique:**
  - In `query.png`, `Run all` uses `l.item` (`weight: 0`) right beside `Format` and `Explain` (`labelled()`, `weight: 1`), making `Run all` look thinner and lower-hierarchy than secondary tools.
  - In `pending.png`, the amber staged dot sits next to `×` (`[ • × ]`), crowding the right side of the tab instead of occupying the close slot and morphing into `×` on hover (the standard macOS document-dirty pattern).
  - In `connect.png`, `"Vein"` in the title bar uses `l.section` (`11 pt` muted `#A4A1A8`) at `x = 80 px`, looking like a stray caption rather than a native macOS window title.
- **Concrete fix:** Give `Run all` `weight: 1` (or `l.ghost` via `labelled`); stack the dirty dot and `×` button in the same `20 × 20 px` slot (dot visible at rest, `×` on tab hover); center `"Vein"` in `13 pt` semibold `TEXT` (`#F4EEEE`) on the Connect title bar.

### 13. Record sidebar lacks field-group spacing, data types, `NULL` controls, and row navigation
- **Seen in:** `shots/record.png`
- **Where:** `pkg/app/draw_table.blood:216-247`
- **Critique:** Inside the `300 px` panel, `gap: 4.0` spaces every label and input almost evenly, reducing visual grouping between fields. Unlike `Structure` and `Filter`, fields show no data type (`bigint`, `jsonb`), no key icon on `id`, no `NULL` toggle button, and no `‹ ›` previous/next row arrows beside `"Row 1"`.
- **Concrete fix:** Wrap each `(label, field)` pair in its own `v.col(..., gap: 5.0)` inside a `gap: 12.0` scroll column (matching `connect.png`'s crisp rhythm), show muted right-aligned type names + key icon on each label row, add a subtle `NULL` pill for nullable columns, and add `‹ ›` row-step buttons in the `"Row 1"` header.

### 14. Statement Log prints `"1 rows"`, packs metadata into one unaligned string, and caps at 7 unscrollable lines
- **Seen in:** `shots/log.png`
- **Where:** `pkg/app/draw.blood:450-474`
- **Critique:** `shots/log.png` visibly reads `catalog 8 ms 1 rows` and `catalog 0 ms 1 rows`. Origin, duration, and row count are concatenated into a single `200 px` string (`draw.blood:469`) with a large ragged gap before the SQL, statements clip off the right edge with no horizontal scroll or click-to-inspect, and the list stops at 7 entries (`shown.len() < 7`) with no vertical scrollbar.
- **Concrete fix:** Pluralize `"1 row"` vs `"N rows"`, align `origin` (`60 px`), `ms` (`52 px` right-aligned), and `outcome` (`76 px` right-aligned) into crisp tabular columns, wrap the full in-memory log in `v.scroll`, and open the `.Value` viewer on row click.

### 15. Connect colour picker wraps circular dots in a boxy square highlight, and Filter keeps `Value` active for `is null` / `is not null`
- **Seen in:** `shots/connect.png`, `shots/filter.png`
- **Where:** `pkg/app/draw_connect.blood:186-197`, `pkg/app/draw_table.blood:55-65`
- **Critique:** In `connect.png`, the active green dot sits inside a `26 × 26 px` rounded square (`l.on`, `radius: 6 px`) instead of a circular selection ring, and there is no visible `"None"` swatch (users must guess to click the selected dot again to clear it). In `filter.png`, switching the operator to `is null` or `is not null` leaves the `Value` text box editable, and the `SQL` mode switch sits at the far right as bare muted text instead of a segmented `Column | SQL` toggle.
- **Concrete fix:** Use `corners: .Circle` with a `1.5 px` `TEXT` ring on the active colour dot plus a dashed/crossed `"None"` swatch first; hide or disable the `Value` input when `filter_op` is `.IsNull` or `.NotNull`, and style `By column` / `SQL` as a compact segmented control matching `Data | Structure`.
