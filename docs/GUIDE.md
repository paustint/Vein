# Vein User Guide

Vein is a PostgreSQL client for macOS, written in Blood. It reads the catalog as you browse it, stages table edits for SQL review, and keeps query tabs as `.sql` files on disk.

---

## Connecting

A new window shows saved connections on the left and the connection form on the right.

- **Saved connections:** Click a saved connection to load it into the form with its password from the system keychain. Double-click it to connect. **Save** updates the loaded entry, also after a rename. Hover over an entry for **Duplicate**, **Copy URL** (without the password), and **Delete**. Click **+ New** for a blank form. The search field matches name, folder, host, database, and environment.
- **Unsaved form edits:** Selecting another connection keeps the edits you made to the first one until the window closes. Select it again to continue, or press **Discard edits**. If an entry or its password was changed in another window, **Save** reports it and overwrites only when pressed again.
- **Fill from URL keeps** the name, environment, read-only setting, folder, colour, startup SQL and SSH tunnel of the form.
- **Fill from URL:** Paste a `postgres://` or `postgresql://` URL into **Connection URL** and press `Enter` or **Fill in**. Other supported libpq parameters (`options`, `connect_timeout`, `sslcert`, `sslkey`, `channel_binding`, and so on) are kept and listed below the field, with **Drop those settings** to remove them. Unsupported parameters are reported. Without `sslmode` in the URL, a stronger mode already in the form is kept; a URL that lowers it is reported. `ssl=true` means `require` unless the URL names a stronger mode. A URL with contradicting SSL settings is refused.
- **Fields:** `Enter` in any field connects. **Colour** tags the connection. **Read-only** connects with `default_transaction_read_only=on` and disables editing.
- **Password:** The eye icon shows or hides the password. While it is hidden, an edit that cannot be matched to the text clears the field; the form reports it, and the keychain keeps the saved password.
- **Save password:** On by default. With it off, the password is used for the connection only, and saving removes a stored one from the keychain, unless another saved connection uses the same keychain account. If the keychain refuses a request, the form shows it.
- **SSL modes:** `disable`, `allow`, `prefer`, `require`, `verify-ca`, and `verify-full`. A new connection starts at `prefer` for this machine and at `verify-full` for any other host, until you choose a mode. Saved connections keep their mode. `verify-full` checks the certificate against `~/.postgresql/root.crt` or, without that file, the authorities the system trusts. For a server with its own CA, set **SSL root certificate** under **Advanced**.
- **Environments:** **Staging** and **Production** show a badge in the title bar and a coloured rule below it. **Production** also starts in manual commit and asks before writes and destructive SQL.
- **SSH tunnel** (under **Advanced**): Enter `host` or `user@host`. Vein runs the system `ssh`, so `~/.ssh/config` and your SSH agent apply. TLS verification uses the database's own host name. A tunnel that stops responding is closed after about 45 seconds. Connection errors name the SSH host and the database address as seen from it.
- **SSH port and key file:** Empty fields use `~/.ssh/config` and the agent. A key file set here is the only key offered. A key with a passphrase must be in the agent.
- **Startup SQL** (under **Advanced**): Runs each time the connection opens, without confirmation, on **Production** too. On a read-only connection it is skipped if it writes. After a restart it runs when you press **Reconnect**.
- **Test connection:** Connects with the settings in the form and reports the server version or the error. **Stop testing** aborts it. **Cancel** aborts a connection attempt.
- **Lost connections:** A bar above the page shows the server's error and whether an open transaction was rolled back. Idle connections are checked as well. Press **Reconnect** to continue. Staged edits and query text are kept.
- **Copying text:** Drag over an error message, the SQL shown in a dialog, a query plan or the dump command to select it, then press `⌘C`. `⌘A` selects all of it and a double click selects a word. Every error also has a copy button.
- **Status bar messages:** Confirmations clear after 5 seconds. Errors stay until another message replaces them.

### Windows and databases

- **Connection menu:** Click the connection name in the title bar to refresh (`⌘R`), copy the connection URL, open **Query history** (`⌘Y`) or the **Statement log** (`⇧⌘L`), fold the sidebar (`⌘\`), open a new window (`⌘N`), or disconnect. It also lists the server's databases and your saved connections.
- **Switching databases:** Click a database to open it in this window, or its **+** to open it in a new one. Staged edits, unsaved text, and open transactions are guarded as on disconnect. A saved connection opens in a new window. In the command palette: **Switch to database**, **Open database**, **Open connection**.
- **Restore:** After a restart Vein restores windows, tabs, filters, sort order, and `WHERE` clauses. Restored `WHERE` clauses run read-only. A restored window takes SSL mode, read-only, environment and startup SQL from the saved connection.
- **Sidebar width:** Drag its edge. Double-click the edge to reset it.

---

## Browsing Schemas

The **Database | Queries** switch at the top of the sidebar selects the catalog or your saved `.sql` files.

- **Catalog loading:** Connecting reads schema names. Expanding a schema reads its tables, views, materialized views, and foreign tables, with **Functions**, **Sequences**, and **Types** in folders. **Extensions** is at the end of the list.
- **Search tables (`⇧⌘F`):** Searches all schemas on the server and lists the first 100 matches. System schemas are included while **System schemas** is on. `schema.table` matches both parts. `Up` and `Down` select, `Enter` opens, `Escape` clears.
- **Filter schemas (`⌘L`):** Separate words with spaces or commas to match any of them, use `*` as a wildcard, and prefix a word with `-` to exclude it. `Enter` expands a schema or opens a table, `⌘Enter` pins a schema, `⌘Backspace` hides it.
- **Pin and hide:** Hover over a schema for its **Pin** and **Hide** icons. The **…** button beside **SCHEMAS** has **Show hidden**, **Pinned only**, **System schemas**, **Unhide all**, and **Refresh schemas**. With a filter typed it also has **Pin all that match** and **Hide all that match**.
- **Refresh:** Hover over a schema or table and click its refresh icon to reload it. **Refresh schemas** reloads the list and every open schema.
- **Command palette (`⌘P`):** Finds tables, schemas, saved `.sql` files, and commands. System tables are excluded. On a schema, `⌘Enter` pins it and `⌘Backspace` hides it.
- **Context menus:** Right-click a schema, table, view, function, tab, query file, row, or column header. A table tab's menu and the command palette have **Reveal in sidebar**; a partition has no row there. From the keyboard, use **Row menu…**, **Table menu…**, or **Schema menu…** in the command palette. Read-only connections show no commands that write.
- **New:** Opens a query tab with a template for a table, view, materialized view, function, or procedure. **Schema…** asks for a name.
- **Definitions:** **Open definition** opens the `CREATE OR REPLACE` statement of a function, procedure, or view in a query tab, with schema-qualified names. **Open DDL** builds the `CREATE TABLE` statement of a table from the catalog.
- **Rename, drop, truncate:** The dialog shows the exact statement. It runs in a block that locks the object and rolls back if the object was replaced since you opened the menu. `CASCADE` is added only when ticked. **Truncate** lists inheriting tables and partitions and includes them only when ticked. If `CASCADE` would remove a table or column that is not listed, the statement is refused. Production connections ask twice. In a `REPEATABLE READ` or `SERIALIZABLE` transaction these commands are refused.
- **Maintenance:** **Analyze**, **Vacuum**, **Reindex**, and **Refresh materialized view** can be stopped in the dialog or with `⌘.`. `VACUUM` and `REINDEX CONCURRENTLY` cannot run inside a transaction.

---

## Browsing Table Data

Click a table or view in the sidebar, or open it from the command palette.

- **Pages:** A page has 300 rows by default (**Settings**, `⌘,`). The toolbar and the status bar show the range and the total, such as `Rows 1–300 of ~12,400`. `~` marks an estimate from the server's statistics. **Next page** in the status bar and the line after the last row open the next page.
- **Count:** **Count** in the status bar runs `SELECT count(*)` for an exact total. Applying changes or refreshing clears it.
- **Toolbar:** **Data | Structure**, **Filter**, **+ Row**, **Refresh**, **Columns**, and **…** for row, import, export, and record sidebar commands.
- **Locked tables:** If another session holds a lock on the table, the tab shows which one and loads when the lock is released. **Stop waiting** or `⌘.` cancels. Other tabs stay usable.
- **Failed loads:** If a page, sort, or filter fails, the previous rows stay on screen. **Try again** repeats the request.
- **Filter by column:** Pick a column, an operator, and a value, then press `Enter` or **Add filter**. `in` and `not in` take comma-separated values. **Any column** searches every column for text or a regular expression.
- **Combining filters:** **Add filter** adds a condition with `and`, **Or** with `or`. Click the word between two chips to change it. Conditions joined with `or` are grouped in brackets. Click a chip to edit it, or its **✕** to remove it.
- **Filter by SQL (`⌘E`):** Write a `WHERE` condition and press `Enter`. `Up` and `Down` step through earlier conditions for the table; the clock icon lists them. A condition from the history runs read-only until you edit it or press **Filter** again.
- **Filter by cell:** `⌘K` shows only the cell's value, `⇧⌘K` excludes it. With several rows selected in one column, all their values are used. Excluding keeps `NULL` rows, as do `does not contain` and `does not match regex`. `!=` and `not in` drop them.
- **Sorting:** Click a column header for ascending, descending, and off. `Shift`-click sorts by several columns.
- **Columns:** Drag a header edge to resize, double-click it to fit, and drag a header to reorder. **Columns** (`⌘F`) finds, shows, and hides columns. Widths and order are saved per table.
- **Foreign keys:** Click the arrow in a foreign-key cell, or press `⌘B`, to open the referenced row. `⌘U` previews it in a dialog. **Referenced by** in the row menu (`⇧⌘B`) lists the tables that reference the row.
- **Opening files:** open a `.sql` file from Finder with Vein, or drop it on a window. Drop a `.csv`, `.tsv` or `.json` file on an open table to import it.
- **Back and forward:** `⌘[` returns to the previous tab, with its filters and cursor. `⌘]` goes forward again.
- **Record sidebar (`⌘I`):** Shows the current row as a form. `‹` and `›` step through rows. `⌘Enter` or **Stage** stages a multi-line value, `Escape` discards it. **NULL** stages `NULL`, and **EMPTY** stages empty text. Query results are shown read-only. **Referenced row** shows the row that the selected foreign-key cell references, read-only; the arrow opens it in a tab. **Selected row** returns to the form.

### Structure

**Structure** lists columns, keys, indexes, constraints, triggers, partitions, comments, sizes, referencing tables, and view SQL. **Copy all** and **Copy DDL** copy it.

- Hover over a column or index and click the pencil, or right-click it, to rename it, change its type, `NOT NULL`, or default, or drop it. **+** beside **COLUMNS** and **INDEXES** adds one.
- The dialog shows the exact SQL, which runs in a transaction. In manual commit it stays uncommitted until you press **Commit**.
- Partitions and inheriting tables that change with a column are listed.
- After a reconnect, refresh before changing the structure. If the column was replaced since the view was loaded, the change is refused.
- In a default or type you edit, an unqualified name means the built-in one first. Write the schema to use your own.

---

## Editing Data

Changes are staged in the grid and written when you apply them. Tables with a primary key or a non-null unique index are fully editable. Tables without one accept new rows; existing rows cannot be changed or deleted. Views, materialized views, foreign tables, and read-only connections are read-only. The reason is shown above the grid.

- **Selecting:** Click a cell to select its row. `Shift`-click or drag the row numbers for several rows, drag across columns for a block of cells, `⌘`-click to add or remove a row. `⌘A` selects the page. `Shift-Space` expands the selection to whole rows, and `Escape` collapses it.
- **Editing a cell:** Double-click or press `Enter`. `Enter` stages the value, `Tab` stages it and moves right, `Escape` cancels. Long values, values with line breaks, and JSON open in the cell editor.
- **Cell editor:** **Stage** (`⌘S` or `⌘Enter`) stages the text, **Set NULL** stages `NULL`, and **Format JSON** reformats without changing values. **Set to empty text** stages `''`. `Escape` closes the editor, and must be pressed twice if the text was changed.
- **Booleans, enums, dates:** `Enter` or a double-click opens a list of values, with **Type a value…** for others. **Set to** in the context menu applies one to every selected cell. `now` is evaluated by the server when you apply.
- **Foreign keys:** Editing a foreign-key cell lists rows of the referenced table with a name column. Type a key or part of a name to search, choose with `Up` and `Down`, and press `Enter`, or click a row. The list shows committed rows, at most 50.
- **NULL:** Use the **NULL** button in the cell editor, or **Set cell to NULL** in the **…** menu.
- **New rows:** **+ Row** stages an empty row and **Duplicate row** a copy. Columns you leave alone get their database defaults.
- **Copying:** `⌘C` copies the selection as TSV, or the bare value of a single cell. `⇧⌘C` opens **Copy special**: TSV, CSV, JSON, `INSERT`, `UPDATE`, `IN (...)`, `WHERE`, and Markdown.
- **Pasting:** `⌘V` puts a single value in the focused cell or in every cell of a selected block. Several rows, or TSV text, are staged as new rows; the first line must name the columns, an empty field is `NULL`, and `""` is empty text.
- **Deleting:** `⌘Backspace` or `Delete` stages or unstages the deletion of the selected rows.
- **Undo:** `⌘Z` and `⇧⌘Z` undo and redo staged changes. **Revert this cell** and **Revert this row** in the context menu drop a single change.
- **Applying (`⌘S`):** The bar above the status bar shows the number of staged changes, with **Discard** and **Review and apply**. The review shows the exact SQL. `⌘S` there applies it in one transaction, or in a savepoint if a transaction is open. **Stop** (`⌘.`) rolls the batch back.
- **Conflicts:** `UPDATE` and `DELETE` check that the row is unchanged since it was loaded. On a conflict the whole batch is rolled back and the row is highlighted. The bar shows your values and the current ones. **Keep theirs** drops your change to that row. **Change this row, even if it is another record** targets the row as shown: PostgreSQL cannot tell whether it is your row or another one that received the same key. Apply again to write the change.

---

## Transactions

The status bar shows `Idle`, `IN TRANSACTION` or `TRANSACTION FAILED` with the transaction's age.

- **Auto commit and manual commit:** Click the mode in the status bar to change it. In manual commit, Vein sends `BEGIN` before each statement that does not manage transactions itself, including `SELECT`. The transaction stays open until you press **Commit** or **Roll back**.
- **Manual control:** **Begin**, **Commit**, and **Roll back** are in the status bar and the command palette. After an error, roll back before running further statements.
- **Confirmation:** Closing a tab or window with staged edits, unsaved text, or an open transaction asks first, as does quitting. Disconnecting is refused while a transaction is open. `UPDATE` and `DELETE` without `WHERE`, `DROP`, `TRUNCATE`, `ALTER … DROP`, and every statement that writes on **Production** ask before running. A write made inside a function is not detected. Closing a window or quitting during a dump or restore asks first and stops it.

---

## Queries

**+ Query** (`⌘T`) opens a query tab. Its text is saved as you type to a `.sql` file in `~/Documents/Vein` (`~/vein` on Linux). **Settings** can set another folder.

- **Files:** The **Queries** sidebar lists folders and `.sql` files. Hover over one to rename or delete it, or to add a query to a folder. Double-click a query to rename it. Drag a query or a folder onto a folder to move it, or below the list to move it to the top level. `⌘O` opens any `.sql` file.
- **External changes:** A file changed on disk is reloaded when you switch to its tab or press `⌘R`. If your text changed too, it is saved beside the file as `<file>.conflict`, and the bar above the editor offers **Reload from disk** and **Overwrite the file**.
- **Running:** **Run** (`⌘Enter`) runs the selection or the statement at the cursor, which is highlighted. **Run all** (`⇧⌘Enter`) runs every statement. Results are limited to 1,000 rows. Several statements give one result button each.
- **Stopping:** **Stop** (`⌘.`) cancels the statement. If it continues, a bar offers **Stop again** and **Disconnect**. All tabs in a window share one session; a tab waiting for another shows **Queued**.
- **Unknown outcomes:** If the connection is lost before the server answers a `COMMIT`, or a statement outside a transaction that can write, Vein reports **UNKNOWN** for it. Check the data before running it again.
- **Errors:** The line and position are highlighted. **Details** shows the server's full message.
- **Explain:** **Explain** shows the plan. **Explain analyze** is in the command palette. **Copy plan** copies it as text.
- **Sorting and filtering results:** Click a result header to sort, or type in **Filter these rows** (`⌘F`). Both apply to the rows held, at most 1,000. **Export** writes the full result in the server's order.
- **Autocomplete:** Suggests schemas, tables, columns, and keywords as you type. `Tab` accepts. After `Up` or `Down`, `Return` accepts as well. `Escape` closes the list, and `⌘J` opens it. Names that need quotes are found without them.
- **Find and replace (`⌘F`):** `Enter` or `⌘G` goes to the next match, `⇧⌘G` to the previous one. **Aa** matches case. **All** replaces every match and is undone with one `⌘Z`. The first 10,000 matches are highlighted.
- **Comments:** `⌘/` comments or uncomments the selected lines.
- **Layout:** Drag the edge between editor and results. Double-click it to reset. **✕** in the results bar closes the results.
- **Query history (`⌘Y`):** Searches the statements you ran and opens one in a new tab. Statements with a redacted password open commented out.
- **Statement log (`⇧⌘L`):** Lists the last 500 statements Vein sent, filtered by origin. Click one to read it in full.

---

## Settings

Open with `⌘,` or **Settings…** in the connection menu.

- **Appearance:** **Dark** or **Light**, for all windows.
- **Text size:** 9 to 24 points, for the grid and the editor. `⌘+`, `⌘-`, and `⌘0` change it anywhere.
- **Rows per page:** 100, 300, 500, or 1000.
- **Folder for saved queries:** A full path. It is created if missing. Existing files stay in the old folder.

---

## Import, Export, and Dumps

Click the folder icon in a path field to choose a file, or type the path. If macOS denies access to a file, allow Vein under **System Settings > Privacy & Security > Files and Folders**.

- **Import:** Open a table and choose **Import…** in its **…** menu, or **Import CSV or JSON…** in the table's context menu. Pick a `.csv`, `.tsv`, or `.json` file and press **Preview**. Set the separator, the header line, and how `NULL` is written. In the mapping table, click a **Table column** cell to choose the target from a searchable list, or skip the column with its cross or `cmd-Backspace`. The grid below shows the first 100 rows. Press **Stage rows**. Rows are staged for review. Errors give the line in the file.
- **Direct import:** **Import directly, without staging** sends the rows with `COPY` in one transaction. CSV files over 4 MB are always imported directly. An error rolls back the import and gives the line in the file. **Stop** cancels it. In manual commit the rows stay uncommitted until you press **Commit**. JSON files are always staged.
- **Export:** Choose **Export…** in the table's **…** menu, or **Export** above a query result. Formats are CSV, JSON, and SQL. **Exact JSON** keeps a JSON `null` and an SQL `NULL` apart. A table export writes every matching row. A query export runs a single read-only statement again to write every row; otherwise it writes the rows held. Exporting to an existing file asks before replacing it.
- **Identity columns:** An SQL export keeps the values of a `GENERATED ALWAYS` identity but leaves its sequence unchanged. Set the sequence after importing.
- **Dump:** **Dump with pg_dump…** in the command palette dumps the table in the active tab, or the whole database. **Dump schema … with pg_dump…** dumps one schema. Vein looks for `pg_dump`, `pg_restore`, and `psql` on `PATH` and in the Homebrew and Postgres.app folders, and warns if the tool is older than the server. The dialog shows the exact command.
- **Restore:** **Restore a dump…** runs `.sql` files with `psql` and custom-format files with `pg_restore`, in one transaction. A `.sql` file with its own `BEGIN` or `COMMIT` is refused. **Stop** rolls the restore back; if the commit was already sent, the outcome is reported as unknown.
- **Hide:** Closes the dialog while a dump or restore runs. Open **Dump** or **Restore** again to see it.

---

## Application Log

Vein writes a log of starts, connections, tunnels, external tools, and errors. Passwords, SQL, and row data are excluded. Choose **Help > Open Log** or **Help > Reveal Log in Finder**, or use the same commands in the command palette.

The file is `~/Library/Application Support/Vein/app.log`. At 1 MB it is renamed to `app.log.1` and a new one is started. If the app stops responding, the log names the action in progress, and a stack sample is written to `app.log.stall.txt`.

---

## Keyboard Shortcuts

### Global and Window

| Shortcut | Action |
|---|---|
| `⌘N` | New window |
| `⌘T` | New query tab |
| Drag a tab | Reorder tabs (`⌘P`: **Move tab left**, **Move tab right**) |
| `⌘W` | Close active tab (or close window if no tabs are open) |
| `⌘Q` | Quit (asks if work would be lost) |
| ``⌘` `` / ``⇧⌘` `` | Next / previous window |
| `⌘P` | Open command palette / quick open |
| `⌘O` | Open `.sql` file |
| `⌘S` | Review staged changes; press again in Review to apply |
| `⌘R` | Refresh catalog, active table (rows, columns and keys) and active scratch file |
| `⌘.` | Cancel the running query, apply, dump or restore |
| `⇧⌘]` / `⇧⌘[` | Next / previous tab |
| `⌘1` … `⌘8`, `⌘9` | Go to that tab / to the last tab |
| `⇧⌘F` | Focus table search in sidebar (switches to Database mode) |
| `⌘L` | Focus schema filter in sidebar (switches to Database mode) |
| `⇧⌘L` | Toggle statement log panel |
| `⌘F` | On a table: the Columns list (show, hide, find). On a query: find and replace; on its result: filter the rows |
| `⌘G` / `⇧⌘G` | Next / previous match |
| `⌘\` | Fold or unfold the sidebar |
| `⌘E` | Open filter row in SQL (`WHERE`) mode and focus it |
| `⌘K` / `⇧⌘K` | Filter table by / exclude current cell's value |
| `⌘B` | Follow foreign key under cursor |
| `⌘U` | Preview the row the foreign key references |
| `⌘[` / `⌘]` | Back / forward |
| `⇧⌘B` | Tables that reference the current row |
| `⌘I` | Toggle Record sidebar |
| `⌘,` | Settings |
| `⌘+` / `⌘-` / `⌘0` | Larger / smaller / default text |
| `⇧⌘C` | Open Copy special menu |
| `⌘Enter` | Run statement at cursor or selection |
| `⇧⌘Enter` | Run all statements (or selection) |
| `⌘J` | Open catalog autocomplete popup |
| `⌘Y` | Open searchable query history |
| `Escape` | Close open menu, palette, dialog, filter dropdown, autocomplete list, or the find bar |

### Connect Screen, Sidebar, Palette, and Dialogs

| Context | Shortcut | Action |
|---|---|---|
| Connect URL field | `Enter` | Fill form from URL |
| Connect form fields | `Enter` | Connect |
| Command palette (`⌘P`) | `Up` / `Down`, `Enter`, `Escape` | Move, accept, close |
| Command palette (on a schema) | `⌘Enter` / `⌘Backspace` | Pin / hide schema |
| Schema filter (`⌘L`) | `Up` / `Down`, `Enter`, `Escape` | Move through schemas and open schemas' tables, expand/collapse or open, clear |
| Schema filter (`⌘L`) | `⌘Enter` / `⌘Backspace` | Pin / hide highlighted schema |
| Sidebar search / filter | `PageUp` / `PageDown` | Scroll sidebar up / down |
| Table search (`⇧⌘F`) | `Up` / `Down`, `Enter`, `Escape` | Choose a table, open it, clear search |
| Filter column dropdown | `Enter`, `Escape` | Pick first matching column / close |
| Filter value box | `Enter` | Add column filter |
| `WHERE` box | `Enter`, `Up` / `Down` | Apply `WHERE` / step through history |
| Columns list (`⌘F`) | `Up` / `Down`, `Enter`, `⌘Enter` | Move, jump to column, toggle visibility |
| Copy special (`⇧⌘C`) | `1`–`8` | Copy as TSV, CSV, JSON, INSERT, UPDATE, IN, WHERE, Markdown |
| Cell editor | `⌘S` or `⌘Enter`, `Escape` | Stage the value / close (twice if changed) |
| Review / Confirm / Value / Dump viewer | Arrows, `PageUp`/`PageDown`, `Home`/`End`, `⌘C` | Scroll text (`Home`/`End` scroll wide lines, with `cmd` to the first and last line) / copy full text |
| WHERE History / Query History / Completion | `Up` / `Down`, `Enter`, `Escape` | Move, accept, close |

### Data Grid

| Shortcut | Action |
|---|---|
| `Up` / `Down` / `Left` / `Right` | Move cursor (`Shift` extends; `cmd` or `ctrl` jumps to edge) |
| `PageUp` / `PageDown` | Move by one screen of rows (`Shift` extends) |
| `Home` / `End` | Start / end of row (`cmd`/`ctrl` jumps to top-left / bottom-right) |
| `Tab` / `Shift-Tab` | Move one column right / left |
| `Shift-Space` | Expand selection to whole rows |
| `Enter` (or double-click cell) | Edit cell inline (or in the cell editor for long, multi-line and JSON values; a viewer where the cell cannot be edited) |
| `Escape` | Collapse selection to current cell (second `Escape` focuses toolbar) |
| `⌘A` (or `ctrl-A`) | Select all rows and visible columns on the page |
| `⌘C` (or `ctrl-C`) | Copy selection as TSV (`Shift` opens Copy special) |
| `⌘V` (or `ctrl-V`) | Paste one value into the cell or block, or copied rows / TSV as staged `NEW` rows |
| `⌘Z` / `⇧⌘Z` | Undo / redo a staged table change |
| `⌘Backspace` or `Delete` | Stage deletion of selected whole rows |
| Inline editor: `Enter` / `Tab` / `Escape` | Commit / commit and move right / cancel |
| `Shift` + vertical wheel | Scroll grid horizontally |

### SQL Editor

| Shortcut | Action |
|---|---|
| `Left` / `Right` / `Up` / `Down` | Move caret (`Shift` extends) |
| `opt-Left` / `opt-Right` (or `ctrl-Left` / `ctrl-Right`) | Move by word |
| `⌘Left` / `⌘Right` (or `ctrl-A` / `ctrl-E`, `Home` / `End`) | Start / end of line |
| `⌘Up` / `⌘Down` (or `⌘Home` / `⌘End`) | Start / end of document |
| `PageUp` / `PageDown` | Move by page |
| `Backspace` / `Delete` | Delete char (`opt` = word, `cmd` = line; `ctrl-K` = to line end) |
| `Tab` / `Shift-Tab` | Accept the suggestion, else indent / outdent |
| `Tab`, `Up` / `Down`, `Escape` in the autocomplete list | Accept, select (then `Return` accepts too), close |
| `⌘/` | Comment or uncomment the lines |
| `⌘A`, `⌘C`, `⌘X`, `⌘V` | Select all, copy, cut, paste |
| `⌘Z` / `⇧⌘Z` | Undo / redo |
