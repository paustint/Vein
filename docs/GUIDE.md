# Vein User Guide

Vein is a PostgreSQL client for macOS, written in Blood. It loads only the schemas, tables, and rows you open, stages table edits for SQL preview before writing, and keeps query tabs as plain `.sql` files on disk.

---

## Connecting

When you open a window, saved connections appear on the left and the connection form on the right.

- **Saved connections:** Single-click a saved connection to load it into the form and fetch its password from the system Keychain; **Save** then updates that entry (even if you rename it). Taking the password out and saving removes it from the Keychain, unless another saved connection uses the same one. A password you did not touch is never written back, and filling the form from a URL without one keeps it. If the entry or its password was changed in another window meanwhile, or you type a connection that is saved already with other settings, Vein says so and saves only when you press **Save** again. Double-click a saved connection to connect right away. Hover over a saved connection to **Duplicate**, **Copy URL** (password omitted), or **Delete** it. Click **+ New** to start a blank form, or search the list by name, folder, host, database, or environment.
- **Fill from URL:** Paste a `postgres://` or `postgresql://` URL into **Connection URL** and press `Enter` or click **Fill in**. Supported extra libpq parameters (`options`, `connect_timeout`, `sslcert`, `sslkey`, `channel_binding`, etc.) are kept and listed below the URL field with a **Drop those settings** button; unsupported parameters are reported below the form. A URL that gives no `sslmode` leaves a stronger SSL mode that is already in the form, and one that lowers it says so. `ssl=true` means `require` unless the URL names a stronger mode; a URL whose SSL settings contradict each other is refused.
- **Connection fields:** Every field has a label above it (`Name`, `Folder`, `Host`, `Port`, `User`, `Password`, `Database`). Pressing `Enter` in any field connects. Click a **Colour** dot to tag the connection (the crossed circle takes the colour off), and check **Read-only** to connect with `default_transaction_read_only=on` and disable editing.
- **SSL modes:** Pick an **SSL mode** from the dropdown (`disable`, `allow`, `prefer`, `require`, `verify-ca`, `verify-full`; default `prefer`). For `verify-ca` and `verify-full`, expand **Advanced** and set **SSL root certificate** to your `.crt` or `.pem` file.
- **Environments:** Pick **Development**, **Staging**, or **Production** from the **Environment** dropdown. `Staging` and `Production` show a badge in the title bar and a 2 px coloured rule beneath it; `Production` also starts in manual-commit mode and asks before running writes or destructive SQL.
- **SSH tunnels and startup SQL:** Expand **Advanced: SSH tunnel, certificate, startup SQL** to configure:
  - **SSH tunnel:** Enter `host` or `user@host` (letters, digits, `. - _ @`; `~/.ssh/config` and your SSH agent apply). Vein runs system `ssh -N -L` on a local `127.0.0.1` port and keeps the original database hostname for TLS verification. It asks the other end every 15 seconds whether it is still there and gives up after three silences, so a tunnel that died in your sleep says so.
  - **SSH port and key file:** Leave them empty to use what `~/.ssh/config` and your agent say. A key file named here is the only key that is tried; **Browse…** picks it. A key with a passphrase has to be in your agent: Vein never asks for one.
  - **Startup SQL:** Runs on the session connection each time you connect (skipped on read-only connections if it writes). On restart, Vein waits for you to click **Reconnect** before running startup SQL again.
- **Testing and cancelling:** Click **Test connection** to verify the settings without leaving the form (reports the PostgreSQL version or error; click **Stop testing** to abort). While connecting, click **Cancel** to abort the attempt or SSH tunnel.
- **When the connection goes away:** Vein notices while you are doing nothing, too (the server restarts, an idle session is ended, the laptop slept). A bar over the page says why, and says so if an open transaction was rolled back with it. Nothing is run again by itself: press **Reconnect**. Staged edits and query text stay.
- **The password field** shows dots, so deleting only some of them clears the whole password (Vein says so). Saving then leaves the one in the Keychain alone.
- **Connection menu and multiple windows:** Once connected, click the connection name (`host / database ▾`) in the title bar to **Refresh (`⌘R`)**, **Copy connection URL**, open **Query history (`⌘Y`)** or **Statement log (`⇧⌘L`)**, fold the sidebar away (**`⌘\`**; drag its edge to resize it, double-click the edge to put it back, and the width is remembered), open a **New window (`⌘N`)**, or **Disconnect**. The menu also lists the server's databases and your saved connections, see below. Each window has its own session and metadata connection. On restart, Vein restores your windows, open tabs, table filters, sort order, and applied `WHERE` clauses (running restored `WHERE` clauses read-only).
- **Switching databases:** The connection menu lists the server's databases, asked for only when you open it. Click one to go there in this window; staged edits, unsaved text and open transactions are guarded just as when you disconnect. The **+** beside a name opens it in a new window instead. Saved connections are listed too, and each opens in a window of its own, so the one you are in stays put. Before anything runs there, Vein checks that the server gave the database you picked, and disconnects if not. If the saved connection was changed since, a restart asks for the password of a database you switched to. Long lists go on in `cmd-P`: **Switch to database**, **Open database**, **Open connection**.

---

## Browsing and Pinning Schemas

Use the **Database | Queries** switch at the top of the sidebar to switch between your database catalog and saved `.sql` files.

- **Lazy catalog:** On connect, Vein fetches schema names only (showing any cached catalog from disk while refreshing). Expanding a schema loads its tables, views, materialized views, and foreign tables, plus expandable **Functions**, **Sequences**, and **Types** folders; **Extensions** sits at the bottom of the list.
- **Search tables (`cmd-shift-F`):** Searches tables across the schemas on the server, system ones only while **System schemas** is on. It says when it is still searching, and when only the first 100 matches are listed. Use `schema.table` to match both parts; `Up`/`Down` choose a table and `Enter` opens it (the first one, if you chose none); press `Escape` to clear.
- **Filter schemas (`cmd-L`):** Click **Filter schemas** next to `SCHEMAS` to filter the list locally. Separate words with spaces or commas to match any of them, use `*` for globs, and prefix `-word` to exclude. While focused there, use `Up`/`Down` to go through the schemas and the tables of open ones, `Enter` to expand a schema or open a table, `cmd-Enter` to pin it, `cmd-Backspace` to hide it, and `Escape` to clear.
- **Pinning and hiding:** Hover a schema row to click its **Pin** or **Hide** icon. Pinned schemas appear in a **PINNED** section above **ALL SCHEMAS**. Click the **`•••`** button next to `SCHEMAS` for **Show hidden (N)**, **Pinned only**, **System schemas**, **Unhide all**, and **Refresh schemas**; while a filter is typed, also **Pin all that match** and **Hide all that match**.
- **Command palette (`cmd-P`):** Click **Go to a table or command** in the title bar or press `cmd-P` to search tables (server-side, never the system's own), schemas, saved `.sql` files, and every command. Choosing a schema opens it in the sidebar even when it is hidden or left out by **Pinned only**, until you filter the list or change what it shows. On a highlighted schema in the palette, `cmd-Enter` pins it and `cmd-Backspace` hides it. The line at the foot of the palette says which keys apply; long lists scroll by wheel or by their bar, and a click outside closes it.
- **Right-click menus:** Right-click (or `ctrl`-click, or a two-finger click) a schema, table, view, function, tab, query file, row, or column header for what can be done with it. `Up`/`Down` move, `Right`/`Left` go in and out of a submenu, `Return` picks, and `Escape` or a click elsewhere closes it. From the keyboard, use **Row menu…**, **Table menu…**, or **Schema menu…** in the command palette. What does not apply is left out or dim: a connection that is read-only, by its own setting or the server's, is offered nothing that writes, and a view cannot be truncated.
- **New:** The **New** group in the schema and table menus, and in the **…** menu beside **Schemas** (there for `public`), opens a query tab with a statement to start from: a table, view, materialized view, function, or procedure. Nothing runs until you run it. **Schema…** asks for a name instead. The sidebar shows what you created once it is committed.
- **Definitions:** **Open definition** on a function, procedure, or view opens its `CREATE OR REPLACE` in a query tab, to be changed and run. Names in it carry their schema, so it means the same whatever your `search_path` is. A materialized view cannot be replaced, and its tab says what to do instead. **Open DDL** on a table rebuilds its `CREATE TABLE` from the catalog, for reading or copying.
- **Refresh:** **Refresh** in a schema's menu reads that schema again; **Refresh schemas** in the **…** menu reads the list and every open schema.
- **Rename, drop, truncate:** These show the exact statement and ask first. `CASCADE` is added only when you tick it. What you clicked is what is changed or nothing is: the statement is sent inside a block that locks the object, checks that it is still the same one, and undoes everything if not (the statement log shows the whole block). **Truncate** empties that one table; tables that inherit from it are listed and emptied only when you tick the box, and a partitioned table needs the tick for its partitions. Dropping a partitioned table lists its partitions first, and does nothing if that list has changed by then. In an open transaction, one that is refused, fails, or is stopped leaves your earlier work as it was. In a `REPEATABLE READ` or `SERIALIZABLE` transaction these are refused, except for refreshing a view. Production connections ask twice. With `CASCADE` ticked, **Truncate** lists the tables it empties through foreign keys and **Drop** those that inherit. If a drop would also take a table or column that is not listed, Vein stops and tells you which.
- **Maintenance:** **Analyze**, **Vacuum**, **Reindex**, and **Refresh materialized view** run from the same kind of dialog and can be stopped there or with `cmd-.`. `VACUUM` and `REINDEX CONCURRENTLY` cannot run inside a transaction: with one open, Vein says so and leaves it alone.

---

## Browsing, Filtering, and Sorting Table Data

Click a table or view in the sidebar (or open it from `cmd-P`) to open a table tab. Pages load 300 rows at a time (or as many as you pick in Settings, `cmd-,`) using keyset paging when sorted by the key alone, or `OFFSET` otherwise.

- **Toolbar:** The table toolbar holds **Data | Structure**, **Filter** (with a count badge when active), **+ Row**, **Refresh**, **Columns**, and **`•••` More actions** (Duplicate row, Set cell to NULL, Delete rows `⌘⌫`, Import…, Export…, Follow foreign key `⌘B`, Copy table DDL, Record sidebar `⌘I`). In **Structure** it holds **Refresh**, **Copy DDL** and **`•••`**, whose menu leaves out what is about rows (import, export and the record sidebar stay).
- **Locked tables:** When another session holds the table (an `ALTER TABLE` in an open transaction, say), the tab says whom it waits for, and goes on by itself once the table is free. **Stop waiting** or `cmd-.` gives up. Your other tabs work meanwhile. A statement of your own that waits for a lock says so in a band under the tabs.
- **Paging and Count:** Use `‹` / `›` and **Count** in the bottom status bar. Vein never runs `SELECT count(*)` automatically, and forgets a count when you apply changes or refresh. If a page, sort or filter fails, the rows and their numbers stay as they were; **Try again** beside the error asks for it once more. While a filter is being waited for, the chips, **Count** and **Export** are still about the rows you see.
- **Filtering:** Click **Filter** to open the filter row under the toolbar; **Column | SQL** at its left picks how to filter.
  - **By column:** Pick a column from the searchable **Column** dropdown (shows column types; press `Enter` to pick the first match), pick an operator from the **Operator** dropdown (`=`, `!=`, `<`, `<=`, `>`, `>=`, `contains`, `does not contain`, `starts with`, `ends with`, `matches regex`, `is null`, `is not null`, `in`, `not in`), type a value (comma-separated for `in`/`not in`), and press `Enter` or click **Add filter**. `is null` and `is not null` take no value.
  - **By SQL (`cmd-E`):** Pick **SQL** in the filter row (or press `cmd-E`) to write a `WHERE` clause. Press `Enter` or click **Filter** to run it, press `Up`/`Down` to step through earlier clauses for this table, or click the clock icon to pick from history. A clause taken from the history runs read-only until you change it or press **Filter** on it again.
  - **From a cell:** Press `cmd-K` to filter to the current cell's value (or `IN (...)` for multiple selected rows in one column), or `cmd-shift-K` to exclude it. Excluding a value keeps the rows that are `NULL` there, unlike the `!=` and `not in` operators. Right-clicking a cell also offers these.
  - **In any column:** Pick **Any column** at the top of the dropdown (or **Search the rows in every column…** in `cmd-P`) to look for a text, or a regular expression, in all of them.
  - **And / or:** **Add filter** narrows the rows further; **Or** adds one that may hold instead of the one before it. The word between two chips turns from `and` to `or` and back when you click it. Chips joined with `or` stand in brackets and count as one.
  - Active filters and `WHERE` clauses appear as chips below the filter bar, with a **Clear all** button on the right. Click a chip to change it, its **✕** to remove it. A change the server refuses leaves the rows as they were and the filter open for correction. The operators that say *not* about a text (`does not contain`, `does not match regex`) keep rows that are `NULL` there.
- **Sorting and columns:** Click a column header to cycle ascending, descending, and off (`Shift`-click for multi-column sort). Drag a header edge to resize (double-click to auto-fit); drag a header onto another to reorder. Widths and order are remembered per table. Click **Columns** (`cmd-F`) for a list under the button to find, jump to (`Enter`), or show and hide (click or `cmd-Enter`) columns while the table stays in view; click outside or press `Escape` to close it.
- **Structure, foreign keys, and record sidebar:** Switch to **Structure** to inspect columns, primary keys, foreign keys, indexes, constraints, triggers, partitions, comments, the estimated number of rows, table and index sizes, referencing tables, view SQL, and **Copy DDL**. Hover a line of it to copy it, or press **Copy all**. All of this is read when you open **Structure**, not before. A foreign-key cell with a value has an arrow, **→**: click it, or press `cmd-B`, to jump to the referenced row. When the column belongs to several foreign keys, a small menu asks which one to follow. A tab of that table with other filters is left alone: the row opens in a tab of its own. Press `cmd-I` (or use `•••`) to open the **Record sidebar**, which shows the current row as a form, for a table with each column's type. `‹` / `›` step through the rows, and **NULL** beside a nullable column stages a `NULL`. **Open in full** under a long value opens it in the cell editor. It also shows rows of query results, without editing.
- **Changing the structure:** In **Structure**, hover a column or an index and press the pencil, or right-click the line: rename a column, change its type, `NOT NULL` or default, drop it, or drop an index. **+** beside **COLUMNS** and **INDEXES** adds one. You always see the exact SQL first, and it runs in a transaction; `CASCADE` is used only if you tick it. An index that keeps a constraint goes with the constraint, not by itself. If the connection was lost or replaced since the view was loaded, refresh first: Vein only changes what it has just seen. In manual commit the change waits for your **Commit**, like everything else. Partitions and tables that inherit change along with a column, and are listed. If a column was swapped for another of the same name since you looked, nothing is done. When you edit a default or type that is there, a name without a schema means the built-in one first; write the schema to use your own of the same name.
- **Referenced by:** Right-click a row and open **Referenced by** (or press `cmd-shift-B`) for the tables that point at it; pick one to see just the rows that do, in a tab of their own.
- **The record sidebar (`cmd-I`):** Drag its edge to resize it (double-click puts it back). A text of several lines opens where it stands when you click it; the small lines icon does the same for a one-line text. `cmd-Enter` or **Stage** stages it, going elsewhere does too, `Escape` leaves it. A field that is `NULL` has an **EMPTY** button for empty text, and **NULL** makes it `NULL` again. Whatever you type in one field is one step for `cmd-Z`.

---

## Editing and Applying Changes

Ordinary and partitioned tables with a primary key or non-null unique index are editable on non-read-only connections. Views, materialized views, foreign tables, and keyless tables open read-only with the reason shown above the grid. Staged edits survive paging, sorting, and filtering.

- **Selecting rows and cells:** Click any cell to select its whole row and focus that cell. `Shift`-click down the same column (or click/drag the `#` row-number gutter) to select multiple whole rows; drag across columns or `Shift`-click another column to select a block of cells. Click the top-left corner or press `cmd-A` to select all rows on the page. From the keyboard, press `Shift-Space` to expand the selection to whole rows, or `Escape` to collapse it (a second `Escape` leaves the grid for the toolbar). With more than one row selected, the status bar says how many.
- **Editing a cell:** Double-click a cell or press `Enter` to edit inline (`Enter` commits, `Tab` commits and moves right, `Escape` cancels). Long values, values with line breaks or control characters, and JSON open in the cell editor instead.
- **The cell editor:** A full multi-line editor for one value. **Stage** (`cmd-S` or `cmd-Enter`) puts the text among the staged changes, **Set NULL** stages a `NULL`, **Format JSON** lays JSON out without touching a value in it, and **Copy** takes the whole text. `jsonb` opens laid out already; changing only its layout is no change. `Escape` closes it, and asks for a second `Escape` if something was typed. An empty editor over a `NULL` changes nothing, so typing and undoing is safe; **Set to empty text** is there when `''` is what you mean. In a read-only table or a query result it is a viewer.
- **Booleans, enums, dates:** `Enter` or a double-click on such a cell opens a list: `true` and `false`, the enum's labels, or `now` and `today`, with `NULL` where the column allows it and **Type a value…** for anything else. Right-click → **Set to** does the same for every selected cell. `now` is worked out by the server when you apply, not by your Mac's clock. In the record sidebar they are one press away. An enum's labels are read the first time you ask for them.
- **Setting `NULL`:** Click the labelled **NULL** button inside the inline cell editor (disabled with a tooltip on `NOT NULL` columns), or choose **Set cell to NULL** from the `•••` menu. No keyboard shortcut sets `NULL` by accident.
- **Inserting, duplicating, copying, and pasting rows:**
  - Click **+ Row** (or **Duplicate row** in `•••`) to stage a new row marked `NEW`, scrolled into view and selected. Untouched columns use their database defaults.
  - Right-click a row to edit or view the value, copy it in any of those formats, filter by it, follow its foreign key, add, duplicate, or delete rows. A row outside the selection is selected first; inside a selection of several rows, copying and deleting take all of them. Deleting stages the rows like any other edit.
  - Press `cmd-C` to copy the selection as TSV (a single cell copies its bare value), or press `cmd-shift-C` for **Copy special** (`1`–`8`: TSV, CSV, JSON, `INSERT`, `UPDATE`, `IN (...)`, `WHERE`, Markdown). `UPDATE` sets the selected columns only. New rows of which some leave a column to its default and others do not are not copied as TSV, where the two would look alike; `INSERT` writes `DEFAULT`.
  - Press `cmd-V` with a single value on the clipboard to stage it in the focused cell, or in every cell of a selected block (one `cmd-Z` takes it back). A single value is one line without tabs, or anything you copied from one cell here. Selecting whole rows does not spread it: only the focused cell takes it.
  - Press `cmd-V` in an editable table grid with rows on the clipboard to paste them (or TSV text from another program) as staged `NEW` rows, scrolled into view and selected. The first line names the columns; an empty field is `NULL` and `""` is empty text.
  - `cmd`-click adds a row to the selection or takes it away.
- **Deleting rows and undoing:** Select whole rows (click a row or press `Shift-Space`) and press `cmd-Backspace` or `Delete` (or choose **Delete rows** in `•••`) to stage or unstage deletion. Press `cmd-Z` in the grid to undo the last staged change and `cmd-shift-Z` to redo it. To give up one change and keep the rest, right-click it: **Revert this cell** or **Revert this row**. Undo brings that back as well.
- **Reviewing, discarding, and applying (`cmd-S`):** When changes are staged, an amber pending bar appears above the status bar with a summary (`N changes: X edited, Y new, Z deleted`), **Discard** (asks before clearing), and **Review and apply ⌘S**. Press `cmd-S` to preview the exact SQL, coloured and with long lines wrapped so none of it is out of sight, in a scrollable dialog with a **Copy** button; press `cmd-S` again to apply in one transaction (or a `SAVEPOINT` if a transaction is already open). While it runs the bar counts (`Applying 12 of 300…`), and **Stop `⌘.`** takes all of it back. Every `UPDATE` and `DELETE` checks `xmin` and `tableoid` and rolls back the whole batch on a conflict, naming and highlighting the row.
- **Settling a conflict:** A bar under the toolbar shows the whole row that has that key now, your values beside theirs first. Read it: PostgreSQL cannot say whether it is your row, changed, or another record that got the key after yours was deleted. **Keep theirs** drops your changes to that row only. **Change this row, even if it is another record** (or **Delete this row, …**) aims yours at the row you were just shown. Neither writes anything: everything else stays staged, and you review and apply as usual. If the row changes yet again before that, it is a conflict again.

---

## Transactions

Transaction state sits in the bottom-right status bar: `Idle`, `IN TRANSACTION <age>`, or `TRANSACTION FAILED <age>`.

- **Auto commit vs. Manual commit:** Click **Auto commit** / **Manual commit** in the status bar to toggle (`Production` connections start in Manual commit). In Manual commit mode, Vein sends `BEGIN` automatically before statements that do not manage transactions themselves. That includes a plain `SELECT`, since a view or function can change things out of sight: **Commit** or **Roll back** when you are done reading too.
- **Manual controls:** Click **Begin**, **Commit**, or **Roll back** in the status bar (or run them from `cmd-P`). After an error inside a transaction, roll it back before running further statements.
- **Safety prompts:** Closing a tab with staged edits or unsaved query text, closing a window, or quitting (`cmd-Q`) while work is staged or a transaction is open asks first (in the active window). Disconnecting refuses while a transaction is open. Destructive SQL (`UPDATE`/`DELETE` without `WHERE`, `DROP`, `TRUNCATE`, `ALTER ... DROP`, or any write on `Production`, including `EXPLAIN ANALYZE` on a write) asks for confirmation before running.

---

## Saved Queries and Scratch Files

Click **+ Query** (`cmd-T`) to open a new query tab. As soon as you type, Vein autosaves it as a real `.sql` file (`query-1.sql`, `query-2.sql`, …) in `~/Documents/Vein` on macOS (`~/vein` on Linux, or `$VEIN_HOME/scratch` if `VEIN_HOME` is set; existing `dbx` folders are adopted automatically). Settings (`cmd-,`) can name another folder, typed or picked with **Browse…**: files are not moved, and open tabs keep the files they have.

- **Queries sidebar:** Switch the sidebar to **Queries** to browse folders and `.sql` files. Click **+ New query**, the folder-open icon (`cmd-O`, to open any `.sql` file by path or name), or the new-folder icon. Hover a folder to add a query inside it, rename it, or delete an empty folder; hover a file to rename or delete it. Deleting one keeps open any tab whose text could not be saved in it, as a query without a file. New files can be read by you alone.
- **External edits:** Switching to a query tab or pressing `cmd-R` reloads the file if another editor changed it on disk. If both disk and Vein changed, Vein keeps the disk file untouched, writes your copy beside it as `<file>.conflict`, and shows **Reload from disk** and **Overwrite the file**. Files save as you type, so `cmd-S` only confirms it; when a save failed or the file is in conflict, use the buttons in the bar over the editor.
- **Running, formatting, and explaining:** Use the query toolbar for **Run (`⌘↩`)** (runs selection or statement at cursor; becomes **Stop `⌘.`** while running, with the elapsed time beside it from the first second), **Run all (`⇧⌘↩`)**, **Format**, **Explain** (`Explain analyze` is in `cmd-P`; **Copy plan** above a plan copies it as text), and the **Query history** clock icon (`cmd-Y`). Ad-hoc results are capped at 1,000 rows without rewriting your SQL; the statement **Run** would send stands on a faint block as the caret moves, so you see it before you run it. Select text to run just that: the selection is red, and the statement it begins in keeps its block. Multiple statements show **Result 1 · 20 rows**, **Result 2 · …** buttons. Errors highlight the offending line and position, with the server's hint when it gives one. A `COMMIT` (or `END`) that has been sent is not stopped; if its answer never arrives, Vein says **UNKNOWN whether the transaction was committed**. The same goes for anything that may write outside a transaction (`INSERT`, DDL, `DO`, a function of your own): when the connection is lost or closed before the answer, it is **UNKNOWN whether it was saved**. Look at the data before running it again. What was in a transaction that was not being committed is rolled back, and what still waited its turn was not sent. When a statement goes on in spite of Stop, a bar says so and offers **Stop again** and **Disconnect**, which asks first if a transaction would be lost. Drag the edge between editor and results to share the space out (double-click puts it back; `cmd-P` has **Split:** commands). All tabs of a window share one session: a statement that has to wait for another tab says **Queued**, and **Stop** in its tab takes only that one out of the queue. After an error, **Details** shows all the server said (detail, hint, and where in which function), ready to copy; so does the button on the line of notices.
- **Sorting and filtering a result:** Click a header above a query's result to sort the rows you got: ascending, descending, then back to the server's order (`Shift`-click adds a column). Type in **Filter these rows** (`cmd-F` while the result has the keyboard) to keep the rows with that text in any column. Nothing is sent to the server, and a new run starts afresh. If the result was cut off at 1,000 rows, only those are sorted and searched, and Vein says so. **Export** still writes the whole result in the server's order.
- **Comments, long lines, brackets:** `cmd-/` puts `-- ` before the line or every selected line, and takes it away again. A line too long for the editor scrolls sideways with the caret, the wheel, or the bar underneath. With the caret at a bracket, its other half is marked too.
- **Find and replace (`cmd-F`):** Opens a bar over the editor with every match marked. `Enter` or `cmd-G` goes to the next, `cmd-shift-G` back, **Aa** minds the case, **Replace** and **All** change them (one `cmd-Z` takes **All** back; it leaves every other line ending in the file alone). Only the first 10,000 matches are marked, but **All** replaces every one, and `Escape` closes it.
- **Autocomplete:** While typing, a short list under the word offers schemas, tables, columns and keywords. Tables and columns you never opened are included: Vein looks them up as you type their names, and at no other time. `Tab` takes the lit one. `Up`/`Down` choose another, and then `Return` takes it as well; until you have used them `Return` just starts a new line. `Escape` closes the list, and a click works too. With no list on screen those keys do what they always do. `cmd-J` opens the full list.
- **Query history and statement log:** Press `cmd-Y` to search past user queries, with where and how long ago each ran, and reopen one in a new tab without running it (statements with redacted passwords reopen commented out). Press `cmd-shift-L` or click the log icon in the status bar to toggle the **Statement log** and filter by origin (`all`, `user`, `data`, `edit`, `catalog`, `system`). It scrolls back over the last 500 statements of this run; click one to read it whole. Drag its upper edge to make it taller or shorter (double-click puts it back; `cmd-P` has **Log: taller** and **shorter**); the height is remembered.

---

## Settings

`cmd-,`, or **Settings…** in the connection menu:

- **Appearance:** **Dark** or **Light**, for all windows. `cmd-P` has it too. It does not follow the Mac's own setting yet.
- **Text size** of the grid and the editor, 9 to 24 points. `cmd-+`, `cmd--` and `cmd-0` (back to usual) do it without the window. Column widths go along.
- **Rows on a page:** 100, 300, 500 or 1000. The table in front starts over with it; others use it from their next first page.
- **Folder for saved queries:** a whole path, made if it is not there.

---

## Import, Export, and `pg_dump` / `pg_restore`

In these dialogs and in **Open file**, **Browse…** opens the Mac's own Open or Save panel; typing the path works too. (The connection form's root certificate is typed.)

- **Import (`•••` → `Import…`):** Enter a `.csv`, `.tsv`, or `.json` file path and press `Enter` or click **Preview**. The separator (comma, semicolon, tab or `|`) is found by itself; click **Fields: …** to change it. Adjust header row, NULL rules (empty/custom token, quoted vs. unquoted, or empty JSON strings as NULL; for JSON columns, whether a string holds JSON, as **Exact JSON** writes it), and click a column mapping to pick its target from the list, or `(leave out)`. Choosing the file again reads it again. Click **Stage rows** to stage inserts for review and single-transaction apply (`cmd-S`). Errors report the source line number.
- **Large CSV files:** Tick **Straight into the table, without staging** to send the rows with `COPY` instead of reviewing them. Files over 4 MB always go this way: the preview shows their first rows, and the file is read as it is sent, so its size does not matter. All rows arrive or none do; an error names the line of the file, and the dialog stays so you can fix the file and preview it again. **Stop**, `Escape` or `cmd-.` ends it with nothing imported. In manual commit, and so on production, the rows wait for your **Commit**; production asks first. Columns left out get their defaults. JSON files are always staged.
- **Export (`•••` → `Export…` on tables, or `Export` on query results):** Enter a file path and choose **Export CSV**, **Export JSON**, or **Export SQL** (or press `Enter` to infer format from the extension). Tables with JSON columns also offer **Exact JSON**, which keeps a JSON `null` and an SQL `NULL` apart. SQL gives a `GENERATED ALWAYS` identity its old values and does not move its sequence; the file says so. Table exports stream all matching rows; query exports re-run a single read-only query to stream every row, or write the kept rows otherwise. Existing files ask for confirmation before replacing, and `Enter` there writes the format you had picked.
- **`pg_dump` and `pg_restore`:** Run **Dump with pg_dump…**, **Dump schema … with pg_dump…**, or **Restore a dump…** from `cmd-P`. With a table tab in front, **Dump with pg_dump…** dumps that table; otherwise the whole database. Vein finds `pg_dump`, `pg_restore`, or `psql` (checking `PATH`, Homebrew, and Postgres.app), warns if the tool is older than the server, shows the exact command before running, with **Copy command** (passing the password via `PGPASSWORD`), and displays scrollable output with errors surfaced at the top. **Stop `⌘.`** ends a running one: a stopped dump leaves the file as it was, and a stopped restore saves nothing. **Hide** lets it go on; opening Dump or Restore again shows it, and also what it said if it failed or was stopped meanwhile. If a restore that was stopped, or lost its connection as it was committing, may have saved something, that is said first. `.sql` restores use `psql` and are all or nothing, so a file with its own `BEGIN`/`COMMIT` is refused; custom-format restores use `pg_restore`.

---

## Keyboard Shortcuts

### Global and Window

| Shortcut | Action |
|---|---|
| `cmd-N` | New window |
| `cmd-T` | New query tab |
| Drag a tab | Put it somewhere else in the row (`cmd-P`: **Move tab left**, **Move tab right**) |
| `cmd-W` | Close active tab (or close window if no tabs are open) |
| `cmd-Q` | Quit (asks if work would be lost) |
| `cmd-P` | Open command palette / quick open |
| `cmd-O` | Open `.sql` file |
| `cmd-S` | Review staged changes; press again in Review to apply |
| `cmd-R` | Refresh catalog, active table (rows, columns and keys) and active scratch file |
| `cmd-.` | Cancel the running query, apply, dump or restore |
| `cmd-shift-]` / `cmd-shift-[` | Next / previous tab |
| `cmd-1` … `cmd-8`, `cmd-9` | Go to that tab / to the last tab |
| `cmd-shift-F` | Focus table search in sidebar (switches to Database mode) |
| `cmd-L` | Focus schema filter in sidebar (switches to Database mode) |
| `cmd-shift-L` | Toggle statement log panel |
| `cmd-F` | On a table: the Columns list (show, hide, find). On a query: find and replace; on its result: filter the rows |
| `cmd-G` / `cmd-shift-G` | Next / previous match |
| `cmd-\` | Fold the sidebar away or bring it back |
| `cmd-E` | Open filter row in SQL (`WHERE`) mode and focus it |
| `cmd-K` / `cmd-shift-K` | Filter table by / exclude current cell's value |
| `cmd-B` | Follow foreign key under cursor |
| `cmd-shift-B` | Tables that point at the current row |
| `cmd-I` | Toggle Record sidebar |
| `cmd-,` | Settings |
| `cmd-+` / `cmd--` / `cmd-0` | Larger / smaller / usual text |
| `cmd-shift-C` | Open Copy special menu |
| `cmd-Enter` | Run statement at cursor or selection |
| `cmd-shift-Enter` | Run all statements (or selection) |
| `cmd-J` | Open catalog autocomplete popup |
| `cmd-Y` | Open searchable query history |
| `Escape` | Close open menu, palette, dialog, filter dropdown, offered names, or the find bar |

### Connect Screen, Sidebar, Palette, and Dialogs

| Context | Shortcut | Action |
|---|---|---|
| Connect URL field | `Enter` | Fill form from URL |
| Connect form fields | `Enter` | Connect |
| Command palette (`cmd-P`) | `Up` / `Down`, `Enter`, `Escape` | Move, accept, close |
| Command palette (on a schema) | `cmd-Enter` / `cmd-Backspace` | Pin / hide schema |
| Schema filter (`cmd-L`) | `Up` / `Down`, `Enter`, `Escape` | Move through schemas and open schemas' tables, expand/collapse or open, clear |
| Schema filter (`cmd-L`) | `cmd-Enter` / `cmd-Backspace` | Pin / hide highlighted schema |
| Sidebar search / filter | `PageUp` / `PageDown` | Scroll sidebar up / down |
| Table search (`cmd-shift-F`) | `Up` / `Down`, `Enter`, `Escape` | Choose a table, open it, clear search |
| Filter column dropdown | `Enter`, `Escape` | Pick first matching column / close |
| Filter value box | `Enter` | Add column filter |
| `WHERE` box | `Enter`, `Up` / `Down` | Apply `WHERE` / step through history |
| Columns list (`cmd-F`) | `Up` / `Down`, `Enter`, `cmd-Enter` | Move, jump to column, toggle visibility |
| Copy special (`cmd-shift-C`) | `1`–`8` | Copy as TSV, CSV, JSON, INSERT, UPDATE, IN, WHERE, Markdown |
| Cell editor | `cmd-S` or `cmd-Enter`, `Escape` | Stage the value / close (twice if changed) |
| Review / Confirm / Value / Dump viewer | Arrows, `PageUp`/`PageDown`, `Home`/`End`, `cmd-C` | Scroll text (it has the keyboard when it opens; `Home`/`End` go along lines wider than the window, with `cmd` to the first and last line) / copy full text |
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
| `cmd-A` (or `ctrl-A`) | Select all rows and visible columns on the page |
| `cmd-C` (or `ctrl-C`) | Copy selection as TSV (`Shift` opens Copy special) |
| `cmd-V` (or `ctrl-V`) | Paste one value into the cell or block, or copied rows / TSV as staged `NEW` rows |
| `cmd-Z` / `cmd-shift-Z` | Undo / redo a staged table change |
| `cmd-Backspace` or `Delete` | Stage deletion of selected whole rows |
| Inline editor: `Enter` / `Tab` / `Escape` | Commit / commit and move right / cancel |
| `Shift` + vertical wheel | Scroll grid horizontally |

### SQL Editor

| Shortcut | Action |
|---|---|
| `Left` / `Right` / `Up` / `Down` | Move caret (`Shift` extends) |
| `opt-Left` / `opt-Right` (or `ctrl-Left` / `ctrl-Right`) | Move by word |
| `cmd-Left` / `cmd-Right` (or `ctrl-A` / `ctrl-E`, `Home` / `End`) | Start / end of line |
| `cmd-Up` / `cmd-Down` (or `cmd-Home` / `cmd-End`) | Start / end of document |
| `PageUp` / `PageDown` | Move by page |
| `Backspace` / `Delete` | Delete char (`opt` = word, `cmd` = line; `ctrl-K` = to line end) |
| `Tab` / `Shift-Tab` | Take the lit name, else indent / outdent |
| `Tab`, `Up` / `Down`, `Escape` with names offered | Take the lit one, choose (then `Return` takes it too), close |
| `cmd-/` | Comment or uncomment the lines |
| `cmd-A`, `cmd-C`, `cmd-X`, `cmd-V` | Select all, copy, cut, paste |
| `cmd-Z` / `cmd-shift-Z` | Undo / redo |
