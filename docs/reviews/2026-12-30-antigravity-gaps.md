# Vein Gap Analysis (Postico / TablePlus Daily-Use Comparison & Doc Drift)

Audited against `docs/GUIDE.md`, `docs/spec/PRODUCT.md`, `docs/ROADMAP.md`, `docs/FEEDBACK-2026-12-30.md`, and the implementation in `pkg/app/`, `pkg/grid/`, `pkg/editor/`, `pkg/model/`, `pkg/sqltext/`, `pkg/runtime/`, `pkg/host/`, `pkg/theme/`, and `pkg/dbx/`.

Items already tracked in `FEEDBACK-2026-12-30.md` (highlighting the statement Run will execute, resizable statement log, right-click context menus for rows/schemas/tables/functions, "New …" in the Schemas `•••` menu, schema/list refresh from context menus, and viewing/creating functions/procedures/views/materialized views) are skipped below.

---

## 1. Missing or Half-Done Features for a Daily Postico / TablePlus User

Ranked from most frequently missed in day-to-day macOS Postgres development to least.

1. **Double-clicking or pressing `Enter` on cells in query results or read-only tables refuses instead of opening the viewer** (`pkg/grid/update.blood:507-527`, `pkg/app/query.blood:209-216`)
   In `grid.begin_edit`, `refusal(d, row, col)` checks `d.read_only` before checking `d.is_long(col)`, `MAX_INLINE_BYTES`, or newlines. On any query result, view, materialized view, foreign table, keyless table, or read-only connection, double-clicking or pressing `Enter` on a JSON blob or long text value emits `EditRefused` (`"Query results are read-only. Open the table to edit."`) instead of opening the viewer; `query.blood` also never sets `data.long` for JSON columns. The viewer is currently reachable there only via `⌘P` → `"View cell value"` (which has no shortcut) or via `"Open in full"` in the Record sidebar (only shown when >60 chars or multi-line).
   *Postico:* Double-clicking a cell or opening the right-hand value sidebar opens a read-only viewer with formatted JSON and copy support on query results and views just like on editable tables.

2. **No `⌘/` toggle-comment shortcut or SQL editor horizontal scroll / soft-wrap** (`pkg/editor/view.blood:354-396`, `pkg/app/draw.blood:11-88`, `docs/STATUS.md`)
   The SQL editor only binds basic cursor motion, selection, clipboard, indent/outdent, and undo/redo — there is no `⌘/` to toggle `-- ` comments on the current line or selection, no line duplication, no matching-parenthesis highlight, and no soft-wrap toggle or horizontal scrollbar for long queries.
   *Postico:* `⌘/` toggles `-- ` comments across the current line or selection, and the editor handles long lines with soft wrapping (or horizontal scrolling) alongside standard macOS text shortcuts.

3. **Autocomplete only knows already-opened schemas/tables and its inline popup cannot be navigated with `↑`/`↓`/`Return`** (`pkg/app/complete.blood:108-228`, `pkg/app/update.blood:209-218, 1726-1740`)
   `completions()` only reads `side.columns` (populated solely when a table tab is opened), expanded/cached schemas, and a 48-word `KEYWORDS` list — connecting and pressing `⌘T` gives zero table or column completions until you manually expand schemas and open each table first, and CTEs, functions, and data types are never suggested. The inline suggestion popup only accepts item 0 on `Tab` or via mouse click (pressing `↑`/`↓` moves the editor caret and dismisses it; keyboard selection requires switching to a separate `⌘J` popup at the top of the window).
   *Postico:* Postico lazily fetches schema, table, and column metadata in the background as you type (even for unopened tables) and shows a caret-anchored popover navigable with `↑`/`↓` and accepted with `Return` or `Tab`.

4. **No database switcher on an active server connection** (`pkg/app/draw.blood:171-186, 336-349`, `pkg/model/catalog.blood`)
   Clicking `connection / database ▾` in the title bar offers no list of other databases on the server (nothing queries `pg_database` except `IDENTITY_SQL` for the current database). Switching databases on localhost or a shared staging server requires disconnecting, editing the `Database` field (or saving a separate profile per database), and reconnecting.
   *Postico:* Postico lists all databases on the server at the root of the connection and in the window breadcrumb, allowing one-click switching or opening another database in a new window/tab.

5. **No client-side sorting or searching/filtering inside query results** (`pkg/app/update.blood:1022`, `pkg/app/update.blood:1503-1511`, `pkg/app/draw_table.blood:382-442`)
   In a Query tab, clicking a result column header is ignored (`SortRequested` is gated on `is_table`), and `⌘F` always opens Find/Replace for the SQL editor. There is no way to sort or search within returned rows without modifying and re-running the query.
   *Postico:* Postico lets you click column headers in query results to sort returned rows locally and filter/search within the result grid.

6. **No single-cell paste (`⌘V`), clickable FK arrows, or reverse-FK ("Referenced by") navigation in the grid** (`pkg/app/table.blood:339-388`, `pkg/app/update.blood:1025-1033`, `pkg/app/filters.blood:202-254`, `pkg/grid/draw.blood:150-235`)
   Pressing `⌘V` on a selected cell in an editable grid only calls `paste_rows` (requiring headered TSV to stage new rows) and refuses plain clipboard values unless you enter inline edit mode first. Foreign-key cells show no visual indicator or clickable jump button, `⌘B` always picks the first FK if a column participates in more than one (`break` in `follow_key`), and there is no way to jump from a parent row to referencing rows in child tables.
   *Postico:* Postico renders a clickable `→` button directly inside foreign-key cells, supports following both outgoing and incoming references, and lets you paste directly into cells.

7. **No Settings / Preferences UI (Light mode / system appearance, font size, scratch folder, row limits)** (`pkg/theme/theme.blood`, `pkg/dbx/main.blood:15-23`, `pkg/model/browse.blood:4`, `pkg/app/state.blood:4`)
   Vein has no Settings dialog (`⌘,`) and no `⌘+`/`⌘-` text zoom: the palette is dark-only, grid/editor font sizes are hardcoded, the scratch SQL folder is hardcoded to `~/Documents/Vein` (overridable only via `VEIN_HOME`), and both the 300-row table page size and 1,000-row query cap are fixed constants.
   *Postico:* Postico provides a standard macOS Settings window (`⌘,`) that respects system Light/Dark appearance and lets you configure fonts/sizes, row limits, and SQL workspace preferences.

8. **Table Structure view is read-only and omits triggers, comments, partitions, and sizes; DDL UI is hidden in `cmd-P` with single-line fields** (`pkg/app/draw_table.blood:186-226`, `pkg/model/catalog.blood:43-55, 148`, `pkg/app/ddl.blood:55-76, 230-247`)
   `COLUMNS_SQL` and `STRUCTURE_SQL` do not load triggers (`pg_trigger`), table/column comments (`pg_description`), child partitions (`RELATIONS_SQL` filters out `relispartition` and Structure never queries `pg_inherits`), or table/index disk sizes and estimated row counts. Nothing in Structure view is editable or individually copyable; `ddl.blood` is only reachable via `⌘P`, puts `CREATE TABLE` column definitions in a single 30px text box, and has no forms for primary keys, foreign keys, check/unique constraints, or triggers.
   *Postico:* Postico's Structure view lets you edit columns, defaults, nullability, indexes, constraints, comments, and triggers inline (with SQL preview before saving) while showing partitions, estimated row counts, and table/index sizes.

9. **Table Filter bar lacks "any column" search, `OR` filters, in-place chip editing, and regex / negated text operators** (`pkg/model/browse.blood:6-20, 62-97`, `pkg/app/draw_table.blood:48-96`, `pkg/app/update.blood:1168-1189`)
   Column filters support only `=`, `!=`, `<`, `<=`, `>`, `>=`, `contains`, `starts with`, `is null`, `is not null`, `in`, `not in` (no `does not contain`, `ends with`, or regex `~`/`~*`), cannot search across all columns, strictly `AND` every chip, and require deleting and recreating a chip just to edit its value.
   *Postico:* Postico's filter bar supports quick search across any column, editable inline filter rows with `AND`/`OR` matching and regex/negated operators, and runs immediately on Return.

10. **Tab & connection switching limits: cannot open a table in two tabs, reorder tabs, jump with `⌘1`–`⌘9`, or switch saved connections while connected** (`pkg/app/update.blood:60-66`, `pkg/app/draw.blood:11-88, 417-460`, `pkg/app/palette.blood:197-205`)
    `open_relation` always focuses an existing tab for the same table OID (preventing side-by-side filtered comparisons of one table), tabs cannot be dragged to reorder, middle-clicked to close, or selected with `⌘1`–`⌘9`, and `⌘P` hides all `"Connect to …"` saved connections whenever a window is connected.
    *Postico:* Postico lets you open any table in a new tab even if already open, drag tabs to reorder, jump with `⌘1`–`⌘9`, and open another saved favorite in a new window/tab at any time from the Favorites window.

11. **Grid horizontal scrolling snaps by whole columns, headers omit column types & multi-sort priority, and status bar shows no selection count** (`pkg/grid/update.blood:330-358`, `pkg/grid/draw.blood:167-169`, `pkg/app/draw_status.blood:15-37`)
    Horizontal wheel scrolling snaps column-by-column (so columns wider than the viewport cannot be scrolled across), column headers hide data types and omit `1`/`2` priority numbers on multi-column sorts, and selecting rows or cells shows no count or numeric summary in the status bar.
    *Postico:* Postico scrolls horizontally smoothly by pixel, exposes column types cleanly, and shows the selected row count in the footer bar.

12. **Record sidebar (`⌘I`) cannot resize, cannot edit multi-line values inline, cannot set `NULL` to `""`, and lacks Copy/FK controls** (`pkg/app/draw_table.blood:228-307`, `pkg/app/filters.blood:259-268`)
    `RECORD_W` is fixed at 300 pt; values with newlines or >2,000 bytes are read-only in the sidebar (forcing `"Open in full"` into a modal); `record_field` maps empty input on a previously `NULL` cell back to `NULL` with no `"Set to empty text"` action; and fields have no per-field Copy button or FK jump arrow.
    *Postico:* Postico's right-hand row/value sidebar is resizable, edits multi-line text and JSON directly inline inside the sidebar, and provides NULL/empty and FK controls per field.

13. **Multi-statement results share one stale status line, `RAISE NOTICE` truncates to 300 chars on one line, and Query History (`⌘Y`) has no full preview, Copy button, or wheel scroll** (`pkg/app/query.blood:209-265`, `pkg/app/draw_table.blood:427`, `pkg/app/history.blood:70-88`)
    `QueryTab` stores a single `message` string, so clicking between `Result 1`, `Result 2`, `Result 3` leaves the status line stuck on the last statement's summary/error. Server notices (`RAISE NOTICE`) render in a single 26px row truncated at 300 chars (`display_text(..., 300)`). Query History truncates each entry to 70 chars on one line, has no preview or Copy button (forcing you to open a new scratch tab to read it), and does not respond to mouse-wheel scrolling.
    *Postico:* Postico tracks per-result counts/messages, displays full scrollable server notices/output, and lets you browse, preview, and copy full statements from query history.

14. **No Redo (`⇧⌘Z`) or per-cell / per-row Revert for staged table edits** (`pkg/model/edits.blood:77-92`, `pkg/grid/draw.blood:395`)
    Staged table edits support `⌘Z` undo, but have no redo stack (`⇧⌘Z` is explicitly ignored by the grid) and no way to revert one specific cell or row without undoing everything staged after it or discarding all staged changes.
    *Postico:* Postico supports both Undo and Redo (`⌘Z` / `⇧⌘Z`) and reverting individual edited rows or cells before saving.

15. **Connection form gaps: no SSH port/key-file/password options, no SSL client cert/key fields or `Browse…` for root cert, no blank-host Unix sockets, fragile password masking, and inability to clear a saved Keychain password** (`pkg/host/tunnel.blood:35-46`, `pkg/app/draw_connect.blood:197-202`, `pkg/app/browse.blood:16-33`, `pkg/app/update.blood:246`, `pkg/model/secret.blood:29`, `pkg/app/conns.blood:88-96`)
    SSH tunnel rejects `:` and spaces (so custom SSH ports and key files require editing `~/.ssh/config`) and runs with `BatchMode=yes` (no password/passphrase prompt). `sslcert`/`sslkey` can only be supplied by pasting a URL, and `sslrootcert` has no `Browse…` button. Leaving `Host` blank for local Unix-socket peer auth is refused. Deleting a single character from a masked password clears the entire field (`model/secret.blood:29`) with no show/hide toggle, and clearing a saved connection's password and clicking Save never deletes the existing Keychain entry (`conns.blood:88-96`).
    *Postico:* Postico's connection form has dedicated SSH port, user, key-file, and password fields, file pickers for SSL CA/client certs and keys, blank-host Unix socket support, and a native macOS secure password field synced with Keychain.

16. **Queries sidebar lacks search, "Reveal in Finder", and drag-to-move; external `.sql` edits are not checked on window focus** (`pkg/app/draw_side.blood:290-335`, `pkg/app/update.blood:1744-1752`)
    `WindowResized { focused }` never calls `check_file`, so editing an open `.sql` file in VS Code / Neovim and switching back to Vein does not reload it until you switch tabs or press `⌘R` (typing right away creates a `.conflict` copy). The Queries sidebar has no search box, no "Reveal in Finder", and moving a file into a folder requires manually typing `folder/name.sql` in Rename.
    *Postico:* Postico reloads externally modified SQL files automatically when returning to the app, supports searching saved queries, and offers Reveal in Finder and drag-and-drop organization.

17. **Import/Export & `pg_dump` friction: sequential 1-by-1 inserts, no import-to-new-table, hardcoded `export` table on query SQL export, no menu entry for `pg_dump`, and no refresh after `pg_restore`** (`pkg/app/import.blood:135-171`, `pkg/app/apply.blood:142-145`, `pkg/app/table.blood:470`, `pkg/app/update.blood:2390-2416`, `pkg/app/draw.blood:336-386`)
    CSV/JSON import stages rows into `apply.blood`, which runs one `INSERT ... RETURNING` per round-trip (very slow over remote links for thousands of rows) and cannot create a new table from a CSV. Exporting a query result as SQL hardcodes `INSERT INTO export (...)` with no table-name field. `pg_dump`/`pg_restore` is absent from all menus (only in `⌘P`), and completing a `pg_restore` does not refresh the catalog or open table tabs.
    *Postico:* Postico imports CSVs fast via `COPY` (into existing or newly created tables), lets you configure export options (delimiter, headers, table name), and refreshes views after import/restore operations.

18. **Sequences, Types, and Extensions only show a 1-line summary** (`pkg/model/objects.blood:23-32`, `pkg/app/update.blood:2140-2152`)
    Clicking a Sequence shows its definition (`starts at`, `steps by`) without its current `last_value`; clicking a composite type just displays `"composite type"` with no attributes; clicking a range type just displays `"range type"` with no subtype.
    *Postico:* Postico opens sequences, enums, domains, and composite types in a detail view showing their current values, fields, and full definitions.

19. **No boolean/enum editing helpers and no jump-to-page / configurable page size** (`pkg/grid/draw.blood:295-330`, `pkg/app/draw_status.blood:25-37`, `pkg/model/browse.blood:4`)
    `boolean` and `enum` cells must be typed verbatim (`t`/`f` or exact enum labels), and paging only steps 300 rows at a time (`‹`/`›`) with no page-size picker or jump-to-first/last-page control.
    *Postico:* Postico offers convenient editing for booleans/enums/NULLs and lets you adjust the row limit or jump to the first/last page from the table footer.

---

## 2. Places Where Docs No Longer Match the Code

### `docs/GUIDE.md`

- **Cell viewer on read-only tables and query results (`GUIDE.md:54-55, 153`):**
  Says double-clicking a cell or pressing `Enter` opens long, multi-line, and JSON values in the cell editor, and *"In a read-only table or a query result it is a viewer."* In code (`pkg/grid/update.blood:507-527`), `begin_edit()` returns early with `EditRefused` whenever `d.read_only.is_some()`, before checking `d.is_long(col)`, `MAX_INLINE_BYTES`, or newlines. Double-clicking or pressing `Enter` on a query result or read-only table never opens the viewer.
- **"Wherever a file path is asked for, Browse… opens the Mac's own Open or Save panel" (`GUIDE.md:88`):**
  The **SSL root certificate** field in the connection form (`pkg/app/draw_connect.blood:200`) asks for a `.crt`/`.pem` file path but has no **Browse…** button; `file_question()` (`pkg/app/browse.blood:16-33`) only supports Import, Export, Open `.sql`, and Dump/Restore.
- **Viewer keyboard shortcuts (`GUIDE.md:139`):**
  Lists *"Review / Confirm / Value / Dump viewer | Arrows, `PageUp`/`PageDown`, `Home`/`End`, `cmd-C` | Scroll text / copy full text."* In code (`pkg/app/viewer.blood:337, 368-378`, `pkg/app/update.blood:1209-1211, 2051`):
  - Opening Review, Confirm, or Value never focuses the viewer widget (and Dump focuses the file-path input), so keyboard scrolling/`cmd-C` in `viewer_input` does not work without clicking inside the text area first.
  - `Home`/`End` scroll horizontally (`x = 0.0` / `x = right`), not vertically; on wrapped SQL viewers (`Review`, `Confirm`, SQL `.Value`), `wide` is false (`width` is passed as `0`), so `Left`, `Right`, `Home`, and `End` are no-ops.
- **Record sidebar on query results (`GUIDE.md:49`):**
  Says the Record sidebar *"shows the current row as a form with each column's type... **Open in full** under a long value opens it in the cell editor. It also shows rows of query results, without editing."* In `pkg/app/draw_table.blood:267-268, 289-292`, column types are only read when `is_table && t.table.meta is .Some(m)` (omitted for query results), and `"Open in full"` does not detect JSON columns in query results (`is_table && t.table.data.is_long(c)` is false).
- **Structure view `•••` menu (`GUIDE.md:42`):**
  Says *"In **Structure** it holds only what applies there: **Refresh**, **Copy DDL** and **`•••`**."* In `pkg/app/draw.blood:370-386`, `•••` in Structure view still shows **Import…**, **Export…**, **Copy table DDL** (duplicating the toolbar button), and **Record sidebar** (which shows grid rows, not structure).
- **Schemas `•••` menu (`GUIDE.md:32`):**
  Lists **Pin all that match** and **Hide all that match** unconditionally, whereas `pkg/app/draw.blood:356-360` only shows those two entries when the schema filter box is non-empty.
- **Command palette (`cmd-P`) vs. System schemas (`GUIDE.md:30, 33`):**
  While sidebar table search includes system schemas when **System schemas** is on (`pkg/app/update.blood:239`), `palette_text` (`pkg/app/palette.blood:311`) sends `model.SEARCH_SQL` unmodified, so `cmd-P` never returns tables in `pg_catalog` or `information_schema` even when **System schemas** is on (even though it does list system schemas themselves at `palette.blood:252`).
- **Statement log retention (`GUIDE.md:83`):**
  Says the Statement log *"scrolls back over this run's statements"*; `pkg/app/state.blood:5` and `pkg/app/update.blood:813` cap the in-app log at the last `500` entries (`LOG_KEEP = 500`).
- **`cmd-S` in query tabs (`GUIDE.md:79`):**
  Says *"Files save as you type, so `cmd-S` only confirms it."* In `pkg/app/update.blood:2148-2155`, when a query tab is `conflicted` or `unsaved`, `cmd-S` silently does nothing.
- **Table-scoped `Dump with pg_dump…` (`GUIDE.md:92`):**
  Only mentions dumping the database or a schema, omitting that invoking **Dump with pg_dump…** while a table tab is active dumps only that table (`pkg/app/update.blood:2045-2050`).
- **Global `Escape` shortcut row (`GUIDE.md:124`):**
  Omits closing the SQL editor's Find and Replace bar (handled in `pkg/app/draw.blood:70-71` and mentioned in prose at `GUIDE.md:81`).
- **`tableoid` check scope (`GUIDE.md:62`):**
  Says *"Every `UPDATE` and `DELETE` checks `xmin` (and `tableoid` on inherited tables)"*; in code (`pkg/model/browse.blood:139`, `pkg/app/table.blood:60`, `pkg/model/edits.blood:255`), `tableoid` is checked on every editable table, not just inherited ones.

### `docs/spec/PRODUCT.md`

- **Principle 4 & `SQL-01` (*"in a folder the user chose"* / *"in a user-chosen folder"*):**
  Scratch folder path is hardcoded (`~/Documents/Vein` on macOS, `~/vein` on Linux, or `$VEIN_HOME/scratch` via env var in `pkg/dbx/main.blood:15-23`); there is no UI or setting for the user to choose a folder.
- **`CONN-04` (*"connection errors shown verbatim with SQLSTATE"*):**
  `dbcore.Event.ConnectFailed` (`pkg/dbcore/types.blood:96`) has only `message: str` and no `sqlstate` field (only query errors carry SQLSTATE). Also `sslcert`, `sslkey`, and `sslcrl` have no form fields (only preserved from pasted URLs).
- **`DATA-07` (*"large/JSON values open in a viewer"*):**
  Not met via double-click / `Enter` on read-only tables and query results (`pkg/grid/update.blood:507-527`).
- **`IO-06` (*"File paths can be picked in the system's Open and Save panels"*):**
  Missing on the connection form's **SSL root certificate** path (`pkg/app/draw_connect.blood:200`, `pkg/app/browse.blood:16-33`).
- **`WIN-04` (*"Every action reachable by keyboard"*):**
  Conflict resolution (`KeepTheirs`, `KeepMine`, `ReadTheirs` in `pkg/app/conflict.blood:119-123`) is not in `cmd-P` and has no shortcuts; DDL and Dump dialogs do not bind `Enter` to run (`pkg/app/ddl.blood:230-247`, `pkg/app/draw_dialog.blood:254-293`); and Review/Confirm/Value/Dump text viewers are not focused on open for keyboard scrolling/`cmd-C`.
- **`SAFE-03` (*"Confirm UPDATE/DELETE without WHERE and destructive DDL on prod"*):**
  The code (`pkg/app/query.blood:29-43`) confirms `UPDATE`/`DELETE` without `WHERE`, `DROP`, `TRUNCATE`, and `ALTER ... DROP` on **all** connections (dev, staging, prod), and confirms **all** writes on `prod` — stricter than the spec text.

### `docs/ROADMAP.md`

- **M0 Mac bring-up & *"Nothing has run on macOS yet"* (`ROADMAP.md:5, 9-17, 56`):**
  Still says *"Nothing is verified on macOS until M0 is done"*, leaves all 6 M0 items unticked, and lists *"Nothing has run on macOS yet | High | M0 first"* in Risks. Per `FEEDBACK-2026-12-30.md`, `STATUS.md`, and `MAC.md`, Vein has already been built and run on macOS (window buttons, sidebar scrolling, live repaint on resize, native `Browse…` panels, and Keychain passwords confirmed working), and `scripts/mac-app.sh` already builds and ad-hoc-signs `dist/Vein.app` with bundled `libpq`.
- **Stale `CONN-03` and `IO-06` notes (`ROADMAP.md:7, 49`):**
  Line 7 still says *"CONN-03 (real Keychain untried)"* and line 49 still says *"`IO-06` (the panels themselves are unseen until the Mac)"*, both contradicted by `FEEDBACK-2026-12-30.md:3-4` (*"Confirmed working on macOS: ... Browse… file panels, saved passwords after the rename"*).
- **M1 checkboxes still unticked (`ROADMAP.md:19-21`):**
  The workspace, async `pq` wrapper, and `testkit` harness remain `[ ]` even though M2–M7 are ticked `[x]` and 436 tests pass (`STATUS.md`). Meanwhile two specific sub-items inside those M1 bullets are genuinely still undone: lazy cell access from `PGresult` (`ARCHITECTURE.md` and `STATUS.md` confirm rows are copied out whole) and `--script` replay (not present in `pkg/dbx/main.blood`).
- **Stale Risks table (`ROADMAP.md:54-62`):**
  - *"Nothing has run on macOS yet"* — already run on macOS.
  - *"Editor widget (selection, IME, clipboard) is big | scope in M4; append-only POC is not proof of the full thing"* — M4 is complete and `pkg/editor/` is fully built.
  - *"libpq bundling/signing on macOS | M0 spike"* — `scripts/mac-app.sh` already exists (`MAC.md`).
  - *"COPY and streaming over non-blocking libpq unproven | spike before IO-03/04"* — `IO-03` and `IO-04` are ticked `[x]` and streaming export is implemented in `pkg/runtime/export.blood` (using single-row libpq streaming rather than `COPY`).
  - *"DNS lookup inside PQconnectStart blocks | measure; resolve separately if needed"* — async resolution is already implemented (`pkg/runtime/driver.blood:556` `l.conn.resolving()`, `STATUS.md` pthreads in `shim.c`).
- **Ticked spec IDs with partial mismatches against `PRODUCT.md`:**
  `[x] SQL-01`, `[x] DATA-07`, `[x] IO-06`, `[x] CONN-04`, and `[x] WIN-04` are all ticked despite the specific code gaps noted under `PRODUCT.md` above.
