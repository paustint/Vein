# Vein Usability Audit

Audited against `docs/spec/PRODUCT.md`, `docs/spec/DESIGN.md`, `pkg/app/*.blood`, `pkg/grid/*.blood`, `pkg/editor/*.blood`, `pkg/model/*.blood`, `pkg/host/host.blood`, and `pkg/dbx/main.blood`.

> **Scope notes**
> - **Already tracked (excluded from this ranking):** traffic lights overlap, resize freeze, sidebar scroll feel, hard-to-read text, crowded table toolbar, grid row select/copy/paste/delete keys, grid column borders, filter column dropdown, unclear `∅` NULL button, Queries tab in sidebar, folder icons, About dialog, keyboard focus rings and resize cursor.
> - **Screenshots (`shots/*.png`):** The `shots/` directory exists, but directory listing requires a shell command (disallowed here) and no filenames are referenced in docs or scripts, so screenshots could not be opened. Every finding below is verified directly against the current UI/update code.

---

## P0 — Broken Flows, Trapped Users, or High Risk of Lost Work

### 1. All long-text dialogs are hard-capped at 20 lines, unwrapped, unscrollable, and uncopyable
- **Flows:** Review/Apply, Query Confirm, Value viewer, Function source, `pg_dump`/`pg_restore`
- **Where:** `pkg/app/draw_dialog.blood:11-26`, `pkg/app/draw_dialog.blood:57-61`, `pkg/app/draw_dialog.blood:220`, `pkg/app/draw_dialog.blood:224-234`
- **Problem:** `lines()` stops after 20 lines (`if n >= 20 { … break }`), has no `v.scroll`, does not wrap long lines (`clip_children: true` cuts off wide SQL/JSON), uses proportional font `l.item`, and offers no Copy button. This silently breaks five flows at once:
  1. **Review (`cmd-S`):** Staged edits or CSV imports with >20 statements hide statements 21+ behind `…`, violating Principle 2 ("previewable action").
  2. **Destructive Confirm:** A multi-line query's `DELETE`/`DROP` past line 20 is invisible in the confirmation dialog.
  3. **Value viewer (`DATA-07`):** Large text/JSON cells cut off at line 20 and cannot be scrolled or copied.
  4. **Function source (`CAT-08`):** Any PL/pgSQL function >20 lines is truncated.
  5. **`pg_dump`/`pg_restore` output:** Errors after line 20 of stderr are hidden.
- **Concrete fix:** Replace `lines()` with a read-only `editor` view (or scrollable monospace text view with horizontal/vertical scroll or soft wrap) plus a **Copy** button and a line/statement count header (e.g., `"47 statements (3 updates, 44 inserts)"` in Review).

### 2. Multi-line, tabbed, or >2 KB cell values cannot be edited anywhere in the UI
- **Flows:** Edit, Record sidebar
- **Where:** `pkg/grid/update.blood:499-504`, `pkg/app/update.blood:600-604`, `pkg/app/draw_table.blood:143-149`, `pkg/app/draw_dialog.blood:57-61`
- **Problem:** Double-clicking a cell with a newline, tab, or >2,000 bytes (e.g., any pretty-printed `jsonb`, bio, or Markdown column) refuses inline editing and opens the read-only `.Value` viewer without explaining why. The Record sidebar (`cmd-I`) also refuses to make it editable and truncates it at 200 characters with no "View/Edit" button. Users have no way to edit those cells short of hand-writing an `UPDATE`.
- **Concrete fix:** Turn `.Value` into a multi-line editor modal (reusing `pkg/editor`) with **Save** (stages the edit when the table is editable and the cell is not generated/bad-UTF-8), **Set NULL** (when nullable), **Format JSON** (when valid JSON), and **Copy**. In the Record sidebar, add an **Open editor** button for multi-line or long values.

### 3. No Undo (`cmd-Z`) for staged edits, and `Discard` wipes all staged work in one unconfirmed click
- **Flows:** Edit, Import, Apply
- **Where:** `pkg/app/draw_table.blood:24-28`, `pkg/app/update.blood:881-888`, `pkg/model/edits.blood:19-97`, `pkg/app/draw.blood:71-118`
- **Problem:** `DESIGN.md` specifies `cmd-Z` to undo the last staged change, but no undo stack exists for table edits. `Discard` sits immediately next to `Apply` and immediately calls `staged.clear()` with no confirmation. One accidental click loses dozens of manual edits or a staged CSV import. There is also no single-cell "Revert" action.
- **Concrete fix:** Maintain a small undo stack of staged mutations on `TableTab` bound to `cmd-Z` (and `cmd-shift-Z` for redo). Add a confirmation prompt before `Discard` whenever `staged.count() > 1` (or an undoable toast), and add **Revert cell / Revert row** to the cell context menu.

### 4. Production status bar paints `IN TRANSACTION` red-on-red and overflows off-screen
- **Flows:** Transaction, Production safety, Errors
- **Where:** `pkg/app/draw.blood:350-380`, `pkg/app/update.blood:1166-1171`
- **Problem:** On production connections, `status_bar` uses `l.warn` (`#7a1f26`) for the bar background **and** `l.warn` (`#7a1f26`) for `"IN TRANSACTION $age"` / `"TRANSACTION FAILED $age"` — making the transaction badge blend into the bar on the exact environment where an unnoticed open transaction is most dangerous. Worse, the bar packs `user@host:port/dbname` + 5 buttons + `w.status` into one unwrapped row; any realistic RDS/CloudSQL hostname pushes `Commit`, `Rollback`, `Log`, and `w.status` (including `"Commit or roll back the open transaction first"` on Disconnect) right off the window edge.
- **Concrete fix:** Keep the status bar neutral (`chrome`), use only the outlined `PRODUCTION` badge + thin accent rule per `DESIGN.md`, and style `IN TRANSACTION` / `TRANSACTION FAILED` with a high-contrast pill (`warning`/`accent`). Move connection identity to the title bar with truncation, keep `Commit`/`Rollback` pinned to the right edge so they can never clip, and promote `w.status` errors to a dismissible toast/banner.

### 5. `cmd-Q` confirmation dialog can open in a hidden background window; multi-window copy/errors hit Window 0
- **Flows:** Multiple windows, Quit, Copy
- **Where:** `pkg/app/update.blood:1007-1013`, `pkg/app/draw_dialog.blood:97-129`, `pkg/dbx/main.blood:101-104, 112-115`, `pkg/host/host.blood:410, 427, 444`
- **Problem:**
  1. `quit()` attaches `.Leave { quit: true }` to the *first* window with unsaved work without focusing or raising it. Pressing `cmd-Q` from Window 2 while Window 1 is behind other apps or on another Space makes `cmd-Q` look completely dead. Also, `.Leave` labels other windows `"Window 2:"` instead of connection names.
  2. `.Copy` and Keychain/config save errors route through `s.windows[0]` / `win: 0` instead of the originating window.
  3. `OpenScratch` (`pkg/app/update.blood:1584-1591`) only checks the current window, allowing two windows to open the same `.sql` file and write `.conflict` copies against each other.
- **Concrete fix:** Put `.Leave { quit: true }` on the window that received `.Quit` (listing each affected window by `profile.name / dbname`), pass `win` on `.Copy`/save errors, and either prevent opening the same scratch file in two windows (focusing the other window) or sync editor state across windows.

### 6. Production manual-commit mode opens a transaction on every plain `SELECT`
- **Flows:** Transaction, Query, Production safety
- **Where:** `pkg/app/query.blood:78-85`, `pkg/app/update.blood:246`
- **Problem:** In manual-commit mode (default on `prod`), `begin_if_manual` sends `BEGIN` before read-only `SELECT` statements. Every ad-hoc read leaves the session `IN TRANSACTION` holding an MVCC snapshot, blocking autovacuum, triggering constant Commit/Rollback prompts, and blocking Disconnect/Quit.
- **Concrete fix:** Only auto-`BEGIN` in manual-commit mode when the statement can write (`sqltext.writes(sql)` or unknown/procedure calls like `CALL`/`DO`), or make read-only `SELECT`s run outside a transaction while still opening a transaction for all writes and staged applies.

### 7. Optimistic concurrency conflict leaves stale `xmin` in staged edits with no per-row resolution
- **Flows:** Edit, Apply, Conflicts
- **Where:** `pkg/app/apply.blood:72-77, 146-156`
- **Problem:** When another user modifies a row you edited, `apply_step` rolls back and reloads the page (`t.base` and `t.xmins` update), **but `t.staged.rows` still stores the old `xmin`**. Re-applying will conflict forever, and the error message tells you `"Discard your change to see theirs"` — forcing you to discard every other staged edit in the table to recover from one row conflict.
- **Concrete fix:** On conflict, show a resolution bar/dialog naming the row with **Yours vs. Theirs** values and two actions per conflicting row: **Keep theirs (drop this row's edit)** and **Keep mine (rebase onto latest `xmin`)**.

---

## P1 — High-Friction Daily-Use Gaps

### 8. Every dialog replaces the entire tab body (grid and editor vanish)
- **Flows:** Context menu / Copy As, Columns, Value viewer, Review, DDL, WHERE History, Export/Import
- **Where:** `pkg/app/draw.blood:259-269`, `pkg/app/update.blood:594-598`, `pkg/app/update.blood:969-973`
- **Problem:** Opening any dialog replaces `table_tab`/`query_tab` completely. Right-clicking a cell wipes the grid to show a full-page `"Copy selection as"` screen; toggling columns hides the table so you cannot see the effect; opening `Add column` hides Structure; and switching tabs (`select_tab`) does not close the dialog, showing Tab A's dialog over Tab B.
- **Concrete fix:** Render context menus, Columns picker, and WHERE history as floating popovers anchored near the click/button (inside `v.stack("all", ...)`), and render Review/Export/Import/DDL as centered sheets over a dimmed scrim so the underlying table/editor stays visible. Close tab-scoped dialogs (or store `dialog` per tab) when switching tabs.

### 9. No native macOS Open/Save panels; users must hand-type file paths everywhere
- **Flows:** Open SQL, Export, Import, `pg_dump`/`pg_restore`, SSL root cert, First launch (scratch folder)
- **Where:** `pkg/app/draw_dialog.blood:79, 164, 199`, `pkg/app/import.blood:173`, `pkg/app/draw.blood:219`, `pkg/app/update.blood:903, 1280-1284, 1325`, `pkg/dbx/main.blood:6-14`
- **Problem:** Every file input asks the user to type a full path into a single-line box (despite `ui.desktop` supporting macOS file dialogs per `docs/BLOOD-NOTES.md:27`). Export starts with an empty path (and clicking `Export CSV` or Import `Preview` with an empty path silently does nothing). The scratch folder is hardcoded to `~/Documents/dbx` with no UI to choose or view it (`SQL-01`).
- **Concrete fix:** Wire macOS `NSOpenPanel` / `NSSavePanel` ("Browse…" / native sheet) to Open SQL, Export (pre-filled with `<table>.<ext>`), Import, `pg_dump`/`pg_restore`, SSL root cert, and a Settings control to choose/reveal the scratch folder. Show inline validation if a typed path is empty.

### 10. Connect screen: clicking a saved connection doesn't connect, breaks `Save`, Enter does nothing, form/list don't scroll, and connecting cannot be cancelled
- **Flows:** First launch, Connect, Reconnect, Multiple windows
- **Where:** `pkg/app/draw.blood:135-139, 177-248`, `pkg/app/conns.blood:39-61, 81-87`, `pkg/app/update.blood:330-340, 1165`, `pkg/app/state.blood:623-628`
- **Problem:**
  1. **No field labels:** Only placeholders exist, so pre-filled fields (`localhost`, `5432`, `postgres`, `postgres`, `prefer`) give zero clue which field is User vs. Database.
  2. **No Enter submit:** Pressing Enter in `postgres:// URL`, `Password`, or any other field does nothing.
  3. **`UseProfile` trap:** Clicking a saved connection fills the form without connecting, shows no selected highlight, and leaves `form.editing = ""`. Editing a field and clicking `Save` is then rejected by `clash()` (`"a connection named X already exists"`).
  4. **No scrolling:** Both the saved connections list (`v.col("saved")`) and the 17-row form (`v.col("form")`) clip off the bottom on smaller screens with no scrollbar.
  5. **No Cancel while connecting:** A hung TCP connect or SSH tunnel has no Cancel button, and `cmd-.` (`cancel()`) only calls `PQcancel` on an active session, never aborting `.Connecting` or closing the tunnel.
  6. **No "Test connection" button** (`DESIGN.md:77`), `sslmode` is unvalidated free text, `save_profile` silently coerces invalid ports to `5432` and allows blank host, and clearing the password box never removes the old password from Keychain (`conns.blood:59-61`).
  7. **Keychain race & `cmd-N` bug:** `App.add_window` pre-fills `profiles[0]` without calling `LoadPassword` (clicking Connect fails with `"no password supplied"`). `PasswordLoaded` overwrites `form.password` without checking whether the user switched to another profile meanwhile.
  8. **Hidden reconnect error & red `"Saved"` text:** `Back to tabs` + `w.conn_error` (`draw.blood:136-139`) stacks vertically inside a 22px clipped `v.col`, hiding the error. Normal status messages (`"Saved"`, `"Connecting…"`) render in `l.bad` error red (`draw.blood:247`).
- **Concrete fix:** Add permanent labels above every field, collapse SSL/SSH/Advanced sections, use dropdowns for Environment and SSL mode, wrap both columns in `v.scroll`, bind Enter to `ApplyUrl` (in URL field) and `Connect` (in form fields), highlight the selected saved profile (single-click selects with `editing` set, double-click connects), add **Test connection** and **Cancel** (disconnecting/closing tunnel during `.Connecting`), carry `account` in `PasswordLoaded`, emit `LoadPassword` in `add_window`, fix `"Back to tabs"` to `v.row`, and style status by severity.

### 11. `cmd-F` in a Query tab opens the Columns dialog instead of Find in SQL; Query toolbar hides Format, Explain, and History
- **Flows:** Query, SQL editing
- **Where:** `pkg/app/draw.blood:83`, `pkg/app/update.blood:1286-1291`, `pkg/app/draw_table.blood:158-192`, `pkg/app/query.blood:96, 196-204`, `pkg/app/update.blood:1577-1583, 1828-1831`
- **Problem:**
  1. Pressing `cmd-F` in a SQL editor opens `"Columns: Enter jumps to one…"` (empty if no results) — there is **no Find/Replace** for SQL files.
  2. `Format SQL`, `Explain`, `Explain Analyze`, and `Query History (cmd-Y)` are all implemented but absent from the Query toolbar (`DESIGN.md:72`).
  3. The editor/results split is fixed at `v.height() * 0.4` (40% of total *window* height, leaving ~4 rows for results when Log is open) and is not draggable.
  4. Query errors and `RAISE NOTICE` output render in a single clipped 22px `text_line`, and Postgres `e.hint` is discarded (`query.blood:196-204`).
  5. Multi-statement result tabs say `"Result 1"`, `"Result 2"` with no row counts/tags, and switching results (`ShowResult`) leaves the previous result's row count or red error message on screen.
  6. `EXPLAIN` renders in proportional font (`l.item`), misaligning the plan tree, with no horizontal scroll or Copy button.
  7. No elapsed timer while running (`"Running…"` stays static), and `cmd-S` silently does nothing in Query tabs (even when `unsaved` is true).
- **Concrete fix:** Add in-editor Find/Replace on `cmd-F` for Query tabs (keeping `cmd-F` for Columns on Table tabs); add **Format**, **Explain**, **History**, and a live elapsed timer (`"Stop (12s)"`) to the Query toolbar; add a draggable splitter; make errors/notices expandable and include `e.hint`; store per-result summary messages and show counts/tags on Result tabs; render `EXPLAIN` in monospace with scrolling and Copy; make `cmd-S` retry save or briefly confirm `"Saved"`.

### 12. Inserting/duplicating a row appends it invisibly at row 301, displays `NULL` for DB defaults, and writes explicit `NULL` if cleared
- **Flows:** Edit (Insert / Duplicate)
- **Where:** `pkg/app/table.blood:78-88, 228-235, 254-273`, `pkg/app/draw_table.blood:10-12`
- **Problem:** Clicking `Insert row` appends the row at the end of the page without scrolling to it, selecting it, or focusing its first cell — on a 300-row page it looks like nothing happened (and on an empty table, the toolbar still says `"no rows"` because `range` uses `base.len()`). All omitted columns render as `"NULL"` instead of `"DEFAULT"`, and if a user edits a cell then clears it via `Set NULL`, Vein stages explicit `NULL` instead of omitting the column, breaking `NOT NULL DEFAULT` columns on apply.
- **Concrete fix:** Immediately scroll to the new row, select it, and focus its first non-generated/non-default cell. Visually distinguish `DEFAULT` (omitted column) from explicit `NULL` on inserted rows, and include staged inserts in the row-range readout (e.g., `"rows 1–300 (+2 new)"`).

### 13. Grid lacks scrollbars, snaps horizontal scroll by whole columns, uses stale viewport size after resize, and silently reorders columns on accidental header drag
- **Flows:** Table data, Query results, Resize
- **Where:** `pkg/grid/draw.blood:102-177`, `pkg/grid/update.blood:245-257, 279-301`, `pkg/app/update.blood:1537-1542`, `pkg/grid/state.blood:60-61`
- **Problem:**
  1. Neither the grid nor the SQL editor (`pkg/editor/view.blood:237-262`) has vertical or horizontal scrollbars, giving zero spatial cue across 300 rows / 40 columns.
  2. Horizontal scrolling (`wheel`) requires moving 50% of a column's width before snapping a whole column; you can never view the right side of a column wider than the viewport.
  3. `WindowResized` never sends `grid.Msg.Viewport`, so keyboard scrolling (`PageDown`, `Right`, `ensure_row`/`ensure_col`) uses stale `800×600` dimensions until the next pointer/key event inside the grid.
  4. Dragging even 1px past a header edge on release silently reorders columns with no drag threshold or drop indicator.
  5. Sort arrows (`▲`/`▼`) are appended *after* `fit(widths[i])` truncation and clip off on narrow columns; multi-column sorts show no priority numbers (`1`, `2`); numbers are left-aligned; PK columns have no key icon.
- **Concrete fix:** Add draggable vertical/horizontal scrollbars (or pixel-based horizontal scroll offset) to grid and editor; dispatch `grid.Msg.Viewport` on layout/resize; require a >=8px drag threshold + ghost/drop line before reordering headers; reserve space for sort arrows + priority index; right-align numeric types and show a PK key icon.

### 14. Import column mapping requires up to N clicks per column, and large imports run 1-by-1 with no progress
- **Flows:** Import, Apply
- **Where:** `pkg/app/import.blood:43, 92-104, 110, 173-216`, `pkg/app/apply.blood:60-115`
- **Problem:**
  1. Changing a file-to-table column mapping uses `cycle_target`, forcing up to 40 clicks to pick a column in a 40-column table.
  2. On a read-only table, the user can load a file and configure every mapping before finally being told `"This table is read-only"` on `"Stage rows"`.
  3. Preview rows dump `col=val   col2=val2` on unaligned clipped single lines; delimiter is hardcoded to `,` unless `.tsv` (blocking `;`-delimited CSVs).
  4. Applying an imported batch executes one `INSERT` per round-trip with a static `"Applying changes…"` banner and zero progress counter (`"Applying 120 / 5,000…"`).
- **Concrete fix:** Disable/block Import immediately on read-only tables (showing the reason); replace click-cycling with a searchable column dropdown per file column; add a delimiter selector (`,`, `\t`, `;`, `|`); render the preview as a mini grid; show `"Applying N / total…"` progress (and consider batching multi-row `VALUES` for pure inserts).

---

## P2 — Clunky Workflows & Discoverability Gaps

### 15. Browsing 300 schemas: two cross-filtering search boxes, no system-schema search, unconfirmed `"Hide all"`, and broken keyboard traversal
- **Flows:** Browse 300 schemas, Sidebar, Command palette
- **Where:** `pkg/app/draw_side.blood:60-66, 110-131`, `pkg/app/schemas.blood:24-25, 55-76, 102-116`, `pkg/model/catalog.blood:47`
- **Problem:**
  1. Typing a table name in `"Search tables"` also filters the Schemas list (`schemas.blood:25`), hiding schemas whose names don't contain the table name, while `"Filter schemas"` does not narrow table search.
  2. `"Search tables"` shows no `"Searching…"`, no `"No tables match"`, and no `"Showing first 100 matches"` notice when `LIMIT 100` truncates results.
  3. `SEARCH_SQL` hard-excludes `pg_catalog` and `information_schema` even when `show_system` is toggled ON.
  4. Clicking `"Hide all"` overflows the 250px bar and silently hides all matching schemas with no confirmation, toast, or undo. There are no visible sidebar controls for **Unhide all** or **Show system schemas** (only in `cmd-P`).
  5. Keyboard arrows in the sidebar only step through schemas (`listed_schemas`), skipping expanded tables and search results; pressing Enter in `"Search tables"` does nothing.
- **Concrete fix:** Merge into one sidebar search field (per `DESIGN.md`) with clear sections (`Tables (100+)` / `Pinned` / `Schemas`), show loading/empty/capped states, respect `show_system` in `SEARCH_SQL`, put `Show hidden / Unhide all / Show system / Hide matching…` in a section `…` menu with a toast+undo on bulk hide, and allow Up/Down/Enter across all visible tree items (schemas, tables, objects, search results).

### 16. Command palette (`cmd-P`) resets selection on async results, runs O(N²) per frame on 300 schemas, and shows Query commands on Table tabs
- **Flows:** Browse 300 schemas, Command palette, Navigation
- **Where:** `pkg/app/draw.blood:145-175`, `pkg/app/palette.blood:41-43, 207-211, 236-247, 284-291`
- **Problem:**
  1. When async `PaletteSearch` finishes, `palette_found` unconditionally resets `p.selected = 0`, overriding a user who already arrowed down to a command or schema.
  2. `commands()` emits `"Dump schema X with pg_dump…"` for every non-system schema (300+ extra items), and `palette_items()` runs on every draw frame using `while !all.is_empty() { all.remove(0) }` (O(N²) shifting ~700+ items per frame).
  3. `"Run statement at cursor"`, `"Run all statements"`, and `"Cancel running query"` are shown on Table tabs (`if has_tab` instead of `if query`).
  4. No backdrop scrim or click-outside to dismiss; `cmd-Enter` (pin) and `cmd-Backspace` (hide) on schema rows are undocumented.
- **Concrete fix:** Preserve the user's selected item across async search updates if they moved off index 0; replace per-schema dump commands with a single `"Dump schema…"` command (or generate lazily when `"dump"` is typed); iterate instead of `remove(0)` and cache palette items on query change; gate Run/Cancel commands on `query`; add a click-outside scrim and a footer hint strip for `cmd-Enter` / `cmd-Backspace`.

### 17. Filter bar & `WHERE` box: draft vs. applied unclear, chips overflow, `is null` keeps value box, and errors leave stale rows visible
- **Flows:** Filter, Errors
- **Where:** `pkg/app/draw_table.blood:32-58`, `pkg/app/table.blood:142-146, 188`, `pkg/app/update.blood:446, 809-812`
- **Problem:**
  1. No visual indicator tells whether `where_draft` matches the currently applied `raw_where`.
  2. `is null` / `is not null` leave the value field enabled and append its text to the chip (`"col is null foo  x"`). `in` / `not in` give no comma-separated syntax hint.
  3. Filter chips sit in a non-wrapping `bar()` and clip off the right edge after 3–4 filters; there is no **Clear all** button.
  4. A syntax/type error in a filter or `WHERE` keeps the *previous query's rows* visible and editable beneath the error line, while hiding read-only/count/hidden-columns notices (`draw_table.blood:49-58`).
  5. `Count` gives no `"Counting…"` feedback, can be spammed, and labels filtered counts `"N rows in total"`. Also, `table.blood:188` advises `"raise the page size"` even though no page-size control exists.
- **Concrete fix:** Hide/disable value input for `is null`/`is not null`, update placeholder to `"a, b, c"` for `in`/`not in`, wrap chips + add **Clear all**, highlight unapplied `WHERE` drafts, dim/lock stale rows on filter error while keeping notices separate, add a `"Counting…"` state with `"N matching rows"` when filtered, and expose a page-size picker (100/300/1000) in the status bar.

### 18. Tab bar overflows with no scroll, hides Query running/unsaved/conflict states, and fixed sidebars cannot collapse
- **Flows:** Navigation, Query, Multiple tabs, Small windows
- **Where:** `pkg/app/draw.blood:4, 254, 316-325`, `pkg/app/draw_table.blood:119`
- **Problem:**
  1. Opening ~7–8 tabs clips rightmost tabs and the `+ Query` button off-screen with no scrolling or overflow menu.
  2. `tab_bar` puts `gap: 6.0` between a tab and its `"x"` button, making it unclear which tab `"x"` closes, and only shows `" *"` for Table staged edits — never showing indicators for `query.running`, `query.unsaved`, or `query.conflicted`.
  3. The 250px left sidebar and 300px right Record sidebar are permanently fixed width and cannot be collapsed/resized; on a half-screen laptop window (750px), only ~200px remains for the data grid.
- **Concrete fix:** Group each tab title + close button inside a single tab pill, add horizontal scroll/overflow dropdown + pinned `+` button, show running/unsaved/conflict badges on Query tabs, and add sidebar collapse toggles (`cmd-\` for left sidebar, toolbar button for Record sidebar) and drag-to-resize handles.

### 19. Record sidebar (`cmd-I`) & Foreign Key (`cmd-B`) editing bugs and zero mouse discoverability
- **Flows:** Record sidebar, Foreign keys, Edit
- **Where:** `pkg/app/draw_table.blood:118-152`, `pkg/app/filters.blood:192-243`
- **Problem:**
  1. Neither Record sidebar nor Follow FK has a visible button or context-menu item — mouse users will never discover them.
  2. Record sidebar has no **NULL** button per field, cannot change `NULL` to `""` (`filters.blood:238`), stages edits on every keystroke with no Esc/revert, allows editing rows marked for deletion (`draw_table.blood:143` omits checking `Deleted`), and omits column types/PK/NOT NULL/FK links.
  3. Following a FK (`cmd-B`) silently wipes existing filters/`WHERE` if the target table is already open in a tab, and always picks the first FK if a column participates in more than one.
- **Concrete fix:** Add a Record sidebar toggle to the table toolbar/overflow menu and `"Follow foreign key"` to the cell context menu + clickable FK arrow icon in grid/record fields; add per-field **NULL** buttons, type/PK badges, deleted-row locking, and commit-on-blur/Enter (with Esc revert) in Record sidebar; open FK jumps in a clean tab or offer a "Back" filter stack instead of silently overwriting user filters.

### 20. Statement Log (`cmd-shift-L`) only shows 7 unscrollable rows and mixes windows; Query History (`cmd-Y`) has no timestamps, preview, or mouse scroll
- **Flows:** Logging, Query history, Multiple windows
- **Where:** `pkg/app/draw.blood:327-348`, `pkg/app/history.blood:47-67`
- **Problem:**
  1. Statement Log keeps 500 entries in memory but only renders the last **7** with no scrolling, mixes entries from all windows without displaying `e.connection` or timestamp, truncates SQL at 90 chars with no click-to-inspect/copy, and has no Close or Clear button.
  2. Query History caps at 18 visible rows with no mouse-wheel scroll, truncates SQL to 100 chars on one line, hides timestamps (`e.at_ms`), duration (`e.ms`), and error text, and has no Copy button (must open a new tab).
- **Concrete fix:** Wrap both panels in `v.scroll`, filter Statement Log to the active window (or show a connection badge + relative timestamp), allow clicking a log/history row to inspect full SQL/error or Copy, and add timestamp + duration + multi-line preview to Query History.

### 21. Export, `pg_dump`/`pg_restore`, and `Copy` silent failures & missing feedback
- **Flows:** Export, Copy, `pg_dump`/`pg_restore`
- **Where:** `pkg/app/update.blood:900-944, 1716-1729`, `pkg/app/table.blood:323, 325, 353`, `pkg/app/dump.blood:160-206`, `pkg/app/draw_dialog.blood:195-221`
- **Problem:**
  1. Clicking Export on a Query tab with no results yet opens the dialog, and clicking `Export CSV` silently closes it and writes nothing.
  2. Table export ignores staged edits without warning; Query SQL export hardcodes `"INSERT INTO export …"` with no table-name input.
  3. `Copy` (`cmd-C`), `Copy special`, and `Copy DDL` give zero confirmation toast; `Copy as UPDATE` without a PK silently copies `"-- UPDATE needs a primary key"` to the clipboard; `Copy as IN (...)` silently drops columns 2..N; `Copy DDL` before Structure loads triggers a load without copying and tells the user nothing (`update.blood:817-826`).
  4. `pg_dump`/`pg_restore` is only in `cmd-P`, has no Copy Command button (and wraps the command mid-word every 110 bytes), has no Cancel button while running, drops error output if the dialog is closed before completion, and never refreshes catalog/tabs after `pg_restore`.
- **Concrete fix:** Disable Export on empty Query tabs; warn when exporting a table with staged edits; show a brief toast (`"Copied 12 rows as TSV"`) and refuse invalid `Copy as UPDATE` with an inline message; auto-copy DDL when `Structure` finishes if requested by `Copy DDL`; add **Copy command**, **Cancel**, and post-restore catalog refresh to the Dump dialog.

### 22. `cmd-R` (Refresh) does not reload table columns, keys, or foreign keys
- **Flows:** Browse, Table data, Structure, DDL
- **Where:** `pkg/app/update.blood:68-76, 1250-1264`
- **Problem:** `Refresh` calls `load_page` instead of `reload_table`. If a table's columns, defaults, primary key, or foreign keys changed (via a Query tab or another client), `t.meta` and `t.fks` stay stale — Structure view shows outdated columns, Insert/Duplicate skips new columns, and edits use the old key until the tab is closed and reopened.
- **Concrete fix:** When a table tab has no staged edits, have `Refresh` re-fetch `COLUMNS_SQL`, `KEYS_SQL`, and `FOREIGN_KEYS_SQL` (calling `reload_table` while preserving current filters/sort/page).

### 23. Autocomplete (`cmd-J` / suggestion strip) is detached from the caret and unusable with Tab/Down
- **Flows:** Query, SQL editing
- **Where:** `pkg/app/complete.blood:183-241`, `pkg/app/draw_table.blood:175-177`
- **Problem:** Suggestions appear in a horizontal bar below the entire editor (displacing the query status line on every word typed) and cannot be accepted with Tab or Down — you must click them or press `cmd-J` (non-standard vs. `Ctrl-Space`/`Tab`) to open a separate top-of-window panel. Before any schema is expanded, `cmd-J` says `"Nothing read so far matches"` without explaining that Vein only completes from opened schemas/tables.
- **Concrete fix:** Anchor a compact completion popup near the caret (or allow `Ctrl-Space` and `Tab`/Up/Down to accept the strip directly without stealing focus until pressed), keep the status line stationary, and add a one-line hint when no tables are loaded yet (`"Expand a schema or open a table to load names"`).

---

## P3 — Polish, Keyboard Continuity, Empty States & Branding

### 24. Keyboard focus is dropped after opening tables, following FKs, closing tabs, and opening Export/Import/Dump/DDL dialogs
- **Flows:** Navigation, Keyboard (`WIN-04`), Export, Import, DDL
- **Where:** `pkg/app/update.blood:94-98, 889-893, 1240, 1280-1284, 1677-1688, 1823`, `pkg/app/ddl.blood:132-149`, `pkg/app/filters.blood:224-229`
- **Problem:** `open_relation`, `follow_key`, `close_tab`, `DiscardAndClose`, `ExportDialog`, `ImportDialog`, `DumpDialog`, and `open_ddl` never call `cmds.focus(...)`. Keyboard users must click after every transition. Also, in `ColumnsDialog` (`draw_dialog.blood:133-145`), `cmd-Backspace` (macOS "delete to start of line") is hijacked to hide/show a column inside a search field, mouse clicks can't jump to a column, and the list caps at 22 rows with no mouse scroll.
- **Concrete fix:** Call `focus_active` after opening/closing/switching tabs and focus the primary text field when opening Export, Import, Dump, and DDL dialogs. In ColumnsDialog, use Space/checkboxes to toggle visibility, add a "Jump" action on row click, and wrap the list in `v.scroll`.

### 25. Scratch file & DDL edge-case rough edges
- **Flows:** Query / Scratch files, DDL
- **Where:** `pkg/app/draw_side.blood:162`, `pkg/app/update.blood:1656`, `pkg/app/files.blood:33-38`, `pkg/app/draw_dialog.blood:90-96`, `pkg/app/ddl.blood:60, 167-170, 222-245`
- **Problem:**
  1. Clicking the `"Scratch files"` header opens the New Folder dialog.
  2. Deleting an empty scratch folder happens immediately with no confirmation, while deleting a non-empty folder fails only into `w.status`.
  3. Closing an unsaved Query tab (`DiscardTab`) shows `"There are changes that have not been applied."` — table-edit copy on a `.sql` file.
  4. External edits to the active `.sql` tab are not checked when the window regains focus (only on tab switch or `cmd-R`), and conflict resolution only offers `"Reload from disk"` (no `"Keep mine / overwrite disk"`).
  5. `CREATE TABLE` DDL puts the entire column definition list in a single 28px text box; Enter doesn't submit DDL dialogs; destructive `"Press Run again"` warnings render in red error style while keeping the button labeled `"Run"`; Structure view has no buttons to launch DDL dialogs.
- **Concrete fix:** Make `"Scratch files"` a non-clickable header; confirm folder deletion; tailor `DiscardTab` copy for Query vs. Table tabs; run `check_file` on window focus and add `"Overwrite disk"` next to `"Reload from disk"`; give `CREATE TABLE` a multi-line box, bind Enter in DDL forms, change the confirmation button to `"Confirm Drop"`/`"Confirm on Prod"`, and link DDL actions from Structure view.

### 26. Empty states, stale messages, read-only buttons, and `"dbx"` branding leftovers
- **Flows:** First launch, Empty states, Errors, Read-only, Reconnect
- **Where:** `pkg/app/state.blood:717-723`, `pkg/model/profiles.blood:96`, `pkg/dbx/main.blood:3, 10-12`, `pkg/app/draw.blood:177-198, 267, 355`, `pkg/app/draw_table.blood:17-22, 56`, `pkg/grid/draw.blood:176`, `pkg/editor/view.blood:119-135`, `pkg/app/session.blood:144`
- **Problem:**
  1. **Branding:** Disconnected window title is `"dbx"`, `application_name` is `"dbx"`, Keychain service and folders are `dbx`, and connected window titles show raw `dbname @ host` instead of `profile.name`.
  2. **Theme drift:** `draw.blood`, `grid/draw.blood`, and `editor/view.blood` still hardcode blue accents (`#2d63c8`, `#2b4a7a`, `#6ea8ff`, `#82AAFF`), violating `DESIGN.md` ("No blue anywhere").
  3. **Empty states:** First launch leaves a blank 360px column on the left; no-tabs workspace has only a single dim line with no clickable `New Query` / `Quick Open` buttons; an empty grid says `"No rows"` both while loading *and* when filters exclude all rows (with no `"Clear filters"` button); an empty filtered schema list goes blank without mentioning hidden schemas.
  4. **Lost connection & restore with startup SQL:** Both only appear in the bottom status bar instead of a clear top banner with a **Reconnect** button.
  5. **Read-only tables & pluralization:** `Insert row`, `Duplicate`, `Delete`, `Set NULL`, and `Import` remain visibly clickable on read-only tables and silently no-op; `"1 columns hidden"` lacks singular/plural handling; `w.status` messages stay stuck indefinitely.
- **Concrete fix:** Rename remaining `"dbx"` strings to `"Vein"` (keeping a config/keychain migration if needed) and include `profile.name` in the window title; centralize `DESIGN.md` crimson/neutral tokens; add actionable empty states and top reconnect banners; disable edit buttons with tooltips on read-only tables; fix `"1 column hidden"`; auto-clear transient status toasts after a few seconds.

---

## Flow Coverage Summary

| Flow | Key Findings |
|---|---|
| First launch | #9 (scratch folder), #10 (no labels, blank left pane, `cmd-N` missing password), #26 (`"dbx"` title & empty states) |
| Connect / Reconnect | #10 (`UseProfile` vs Save clash, no Enter, no scroll, no Cancel, no Test, hidden reconnect error, Keychain race), #26 (lost-connection banner) |
| Browse 300 schemas | #15 (competing search boxes, `SEARCH_SQL` skips system schemas, silent bulk hide, schema-only keyboard nav), #16 (`cmd-P` O(N²), async reset) |
| Filter & Sort | #13 (no sort priority numbers, clipped arrows, accidental reorder), #17 (draft vs applied `WHERE`, `is null` value box, chip overflow, stale rows on error, `Count` UX) |
| Edit | #2 (multi-line/>2 KB uneditable), #3 (no Undo, unconfirmed Discard), #12 (insert off-screen, `DEFAULT` vs `NULL`), #19 (Record sidebar NULL/delete bugs) |
| Apply & Conflicts | #1 (Review truncated at 20 lines), #7 (stale `xmin` on conflict, no per-row resolution), #14 (no progress on large batches) |
| Transaction | #4 (red-on-red prod badge, status bar overflow), #6 (prod manual commit opens tx on plain `SELECT`), #4 (Disconnect tx failure hidden in `w.status`) |
| Query & Scratch files | #1 (Confirm/Value truncated), #11 (`cmd-F` hijacked, missing Format/Explain/History buttons, fixed 40% split, clipped errors, stale multi-result status, proportional EXPLAIN), #18 (tab overflow/missing badges), #20 (Log/History limits), #23 (autocomplete UX), #25 (scratch conflicts, `DiscardTab` wording) |
| Export | #9 (no Save sheet, empty path silent no-op), #21 (empty query silent export, staged edits unwarned, hardcoded `"export"` table), #21 (`pg_dump` dialog) |
| Import | #9 (no Open sheet), #14 (click-cycle mapping, late read-only refusal, unaligned preview, fixed delimiter, 1-by-1 inserts) |
| Errors | #1 (20-line truncation), #4 (overflowing `w.status`), #10 (clipped reconnect error), #11 (1-line clipped query errors & missing `hint`), #17 (stale rows kept on filter error) |
| Empty states | #12 (`"no rows"` with staged inserts), #15 (empty search/schema filter), #26 (first launch, no tabs, loading vs filtered empty grid) |
| Multiple windows | #5 (`cmd-Q` in background window, `windows[0]` clipboard/errors, dual-window scratch file conflicts), #10 (`cmd-N` skips Keychain), #20 (mixed Statement Log) |
