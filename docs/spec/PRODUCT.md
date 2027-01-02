# Product spec

A fast, native-feeling PostgreSQL client for macOS, written in Blood. Postgres only.
Linux is a development/test host and a nice-to-have target.

**Principles**
1. Never pay for what you did not open (catalog, rows, counts).
2. Nothing writes to the database without a visible, previewable action.
3. Transaction state is always on screen.
4. Files are files: scratch SQL is plain `.sql` in an ordinary folder (`~/Documents/Vein`).
5. Few settings, good defaults.

Each requirement has an ID. **P0** = first daily-usable release, **P1** = next, **P2** = later.
A requirement is done only when a test named with its ID passes (see ../TESTING.md).

## Connections (CONN)
| ID | P | Requirement |
|---|---|---|
| CONN-01 | P0 | Create, edit, duplicate, delete saved connections; folders, search, colour, environment tag (dev/staging/prod) |
| CONN-02 | P0 | Paste a `postgres://` URL to fill the form; copy a connection as URL (password omitted) |
| CONN-03 | P0 | Password in macOS Keychain, never in the config file or logs |
| CONN-04 | P0 | SSL modes and root cert as libpq supports them, `verify-full` for a new connection to another machine, never weakened without a word, contradictions refused; connection errors shown verbatim (libpq gives no SQLSTATE for them), but for the address of a tunnel, see CONN-05, statement errors with their SQLSTATE in the log |
| CONN-05 | P1 | SSH tunnel using system `ssh` (respects ~/.ssh/config, agent, jump hosts). An error through it names the SSH host and the database's own address |
| CONN-06 | P1 | Startup SQL per connection |
| CONN-07 | P0 | Connect and disconnect never freeze the UI; lost connection is shown, while idle too and with the transaction it took, and can be reconnected; nothing is run again by itself |
| CONN-08 | P1 | Test connection: tries the form's settings on a connection of its own, says what came of it, and can be stopped |
| CONN-09 | P1 | The connection menu lists the server's databases, asked for when it opens; one is switched to under the same guards as disconnecting, or opened in a new window. A saved connection opens in a new window while connected |
| CONN-10 | P1 | SSH port and identity file in the form, over what `~/.ssh/config` says; empty means what it says |
| CONN-11 | P1 | A button at the password shows and hides it; hidden when the form opens |
| CONN-12 | P1 | Save password, on by default, for each connection. What was typed in the form stays with its connection when another is chosen. A refusal by the keychain is shown in the form |

## Windows and navigation (WIN)
| ID | P | Requirement |
|---|---|---|
| WIN-01 | P0 | Multiple windows, each bound to one connection + database with its own session |
| WIN-02 | P0 | In-window tabs (table, query) |
| WIN-03 | P0 | Command palette / quick open (cmd-P) over tables, schemas, scratch files, commands |
| WIN-04 | P0 | Every action reachable by keyboard |
| WIN-05 | P1 | Restore windows and tabs after restart |
| WIN-06 | P1 | Right-click (ctrl-click) menus at the pointer for rows, headers, schemas, tables, routines, tabs and query files: inside the window, submenus, keyboard, only what applies |
| WIN-07 | P1 | cmd-1 to cmd-8 go to that tab, cmd-9 to the last |
| WIN-08 | P1 | Settings (cmd-,): text size of grid and editor (cmd-plus, cmd-minus, cmd-0), rows on a page, folder of saved queries; remembered |
| WIN-09 | P1 | Drag a tab to another place in the row; by keyboard from the palette; the order is restored |
| WIN-10 | P1 | Dark or light, a setting, remembered; every colour from one palette, readable in both |
| WIN-11 | P1 | Shortcuts of macOS that Vein does not bind reach macOS: cycling windows, locking the screen, logging out |
| WIN-12 | P1 | Dialogs stand in the middle of the window and scroll when it is too small for them; the palette stands near the top, menus at their button |
| WIN-13 | P1 | Icon buttons have tooltips; only the control pressed or focused is outlined; text on filled buttons has a contrast of 4.5:1 in every state, in both appearances |
| WIN-14 | P1 | Every error can be copied. A refused action says why, where it can be seen, until the reason is gone |
| WIN-15 | P1 | The words of the app follow the UI text rules in CLAUDE.md |
| WIN-16 | P1 | Back and forward through the tabs that were in front, by cmd-[ and cmd-] |
| WIN-17 | P1 | A .sql file opens from Finder or the Dock; .sql, .csv, .tsv and .json files can be dropped on a window |
| WIN-18 | P1 | Error messages, the SQL shown in dialogs, query plans and the dump command are selected with the pointer and copied with cmd-C; cmd-A selects all of one, a double click a word |
| WIN-19 | P1 | A confirmation or a passing refusal leaves the status bar after five seconds; errors, unknown outcomes and connection states stay |

## Catalog browsing (CAT)
| ID | P | Requirement |
|---|---|---|
| CAT-01 | P0 | On connect load schema names only |
| CAT-02 | P0 | Load a schema's relations only when it is expanded |
| CAT-03 | P0 | Load columns/indexes/constraints only when a table is opened |
| CAT-04 | P0 | Search tables across all schemas with one bounded server-side query, independent of what is loaded |
| CAT-05 | P0 | Filter the schema list; pin and hide schemas per connection. From the filter the arrows go through open schemas' tables too, and Return opens one |
| CAT-06 | P1 | On-disk catalog cache shown instantly, refreshed in background; manual refresh |
| CAT-07 | P1 | Structure view: columns, indexes, constraints, foreign keys, triggers, comments, partitions, estimated rows and sizes, DDL; every line can be copied. Read only when it is opened |
| CAT-08 | P2 | Views, functions, sequences, types, extensions in the tree |
| CAT-09 | P1 | New table, view, materialized view, function, procedure from a template in a query tab, never run by itself; new schema |
| CAT-10 | P1 | The definition of a routine, view or table opens in a query tab, by oid |
| CAT-11 | P1 | Refresh the schema list, or one schema only |
| CAT-12 | P1 | A refresh button on the row of a schema and of a table, shown on hover |

## Table data (DATA)
| ID | P | Requirement |
|---|---|---|
| DATA-01 | P0 | Virtualized grid with row and column scrolling |
| DATA-02 | P0 | Paging (default 300 rows): keyset on a unique key, OFFSET otherwise; never an automatic count(*) |
| DATA-03 | P0 | Sort by column(s), server side |
| DATA-04 | P0 | Quick filter per column (equals, contains, null, in list) and filter from a cell's value; excluding a value keeps NULLs |
| DATA-05 | P0 | Free-form WHERE box with history |
| DATA-06 | P0 | Show/hide and find columns |
| DATA-07 | P0 | NULL visibly distinct from empty string; large/JSON values open in a viewer, editable or not |
| DATA-08 | P1 | Record sidebar (one row as a form) |
| DATA-09 | P1 | Follow a foreign key, by keyboard or by an arrow in its cells; asks which when the column has several |
| DATA-10 | P1 | Resize and reorder columns, remembered per table |
| DATA-11 | P1 | The status bar counts the selected rows |
| DATA-12 | P1 | A filter may look in every column; operators for does not contain, ends with and regular expressions. Negated text operators keep NULLs |
| DATA-13 | P1 | Filters are joined with AND or OR; what is joined with OR stands in brackets, on screen as in the SQL |
| DATA-14 | P1 | A filter is changed in place; one the server refuses goes on being edited, over the rows of before |
| DATA-15 | P1 | From a row to the rows of other tables that point at it. The keys are read when first asked for |
| DATA-16 | P1 | Record sidebar: resizable, texts of several lines edited in place, empty text and NULL told apart |
| DATA-17 | P1 | What waits for a lock says so, for which table or statement and who holds it, and can be stopped. Opening a locked table leaves the other tabs usable |
| DATA-18 | P1 | The toolbar and the status bar say which rows are shown and of how many, estimated from the catalog until counted; the end of a page says that more follow |
| DATA-19 | P1 | The row a foreign key points at can be read in a dialog without leaving the table, and opened from there; cmd-U, the row menu and the palette |
| DATA-20 | P1 | The record sidebar can show the row that the selected cell references in place of the selected row, read-only; it follows the selection, and says why when there is no such row. The choice is kept across restarts |

## Editing and transactions (EDIT)
| ID | P | Requirement |
|---|---|---|
| EDIT-01 | P0 | Inline edit, insert, duplicate, delete rows as STAGED changes, highlighted |
| EDIT-02 | P0 | Preview the exact SQL before applying |
| EDIT-03 | P0 | Apply in one transaction (cmd-S); any mismatch rolls back everything |
| EDIT-04 | P0 | Optimistic concurrency with `xmin`; a conflict names the row |
| EDIT-05 | P0 | Without a primary key or non-null unique key, rows can be added (new row, paste, import) but none changed or deleted, with the reason shown |
| EDIT-06 | P0 | Staged changes survive paging, sorting and filtering |
| EDIT-07 | P0 | Manual-commit mode with Commit/Rollback; state (idle / in tx / failed) and age always visible |
| EDIT-08 | P0 | Closing a window or quitting with staged changes or an open transaction asks first |
| EDIT-09 | P1 | Multi-line editor for long, multi-line and JSON values: stage, NULL, format, copy |
| EDIT-10 | P1 | A conflict is settled per row (theirs or mine), without discarding the rest or writing over anything unseen; the whole row now at the key is shown, and changing it takes an action that says it may be another record |
| EDIT-11 | P1 | cmd-V stages a single value in the selected cell or block; rows still paste as new rows |
| EDIT-12 | P1 | Redo for staged changes, and revert of single cells and rows, itself undoable |
| EDIT-13 | P1 | Cells that hold a boolean, an enum or a date offer their values: true and false, the labels, now and today as the server has them; NULL where it is allowed. An enum's labels are read when first asked for |
| EDIT-14 | P1 | Editing a foreign key lists the rows it may point at, each with its key and the column that names it; typing searches both, arrows and Return or a click choose, and a key can still be typed. Rows are read when editing starts, at most 50 at a time |

## SQL and scratch files (SQL)
| ID | P | Requirement |
|---|---|---|
| SQL-01 | P0 | New scratch tab instantly; autosaved to a real `.sql` file in an ordinary folder (`~/Documents/Vein`; `VEIN_HOME` moves it) |
| SQL-02 | P0 | Sidebar of scratch files with folders; rename, delete, open any external `.sql` |
| SQL-03 | P0 | Pick up external edits; never silently overwrite a newer file |
| SQL-04 | P0 | Editor: selection, clipboard, undo/redo, line numbers, keyword highlighting |
| SQL-05 | P0 | Run statement at cursor or selection (cmd-Enter); multiple results |
| SQL-06 | P0 | Cancel a running query; one that waits behind another tab's is shown as queued, and stopping it touches only it |
| SQL-07 | P0 | Row cap on ad-hoc results without rewriting the user's SQL |
| SQL-08 | P0 | Errors point at the offending position; all of an error (detail, hint, context) and of the notices can be read and copied |
| SQL-09 | P1 | Schema-aware autocomplete, of tables and columns never opened too: looked up while typing, never on connect. The inline list takes up/down, Tab and Escape, and Return once the arrows were used, and only while it is shown |
| SQL-10 | P1 | EXPLAIN view; formatter |
| SQL-11 | P1 | Find and replace in the editor |
| SQL-12 | P1 | What Run would send is highlighted before it runs, and is exactly what is sent; a selection stands out more, with its statement still marked |
| SQL-13 | P1 | Editor: cmd-/ comments lines; long lines scroll sideways with the caret in view; the matching bracket is marked |
| SQL-14 | P1 | A result's rows can be sorted by header and filtered by text, locally; says so when the result was cut off |
| SQL-15 | P1 | In the sidebar, queries and folders are dragged into, between and out of folders; a name that is taken is refused. A double click on a query renames it |
| SQL-16 | P1 | The results of a run, a plan or an error can be closed, which gives the editor the whole tab |

## Logging (LOG)
| ID | P | Requirement |
|---|---|---|
| LOG-01 | P0 | Every statement sent is logged: time, connection, origin (user / app catalog / edit), duration, rows, error |
| LOG-02 | P0 | Log panel with filter by origin; log also written to a JSONL file with rotation |
| LOG-03 | P1 | Searchable query history; reopen into a scratch tab |
| LOG-04 | P1 | Log panel can be dragged taller and shorter; the height is remembered |
| LOG-05 | P1 | A log of the app itself, without SQL, rows or passwords, opened from the Help menu and the palette; it says what was being done when the app stopped responding |

## Copy, export, import (IO)
| ID | P | Requirement |
|---|---|---|
| IO-01 | P0 | Copy selection as TSV, CSV, JSON |
| IO-02 | P0 | Copy special: INSERT, UPDATE, IN (...) list, WHERE clause, Markdown |
| IO-03 | P1 | Export table/query (with current filter) to CSV, JSON, SQL, streamed |
| IO-04 | P1 | Import CSV and JSON: preview, column mapping, NULL vs empty control, one transaction, error with line number |
| IO-05 | P1 | pg_dump / pg_restore wrapper with version check, showing the exact command |
| IO-06 | P1 | File paths for import, export, dump, restore and SQL files, for the connection's key and certificate and for the folder of saved queries can be picked in the system's Open and Save panels, from a button inside the field; the app keeps running while a panel is open |
| IO-07 | P1 | A CSV file goes straight into its table with COPY, however large: read piece by piece, all rows or none, an error with the line in the file, progress, stoppable |
| IO-08 | P1 | A file that cannot be read or written says why: missing, a folder, denied (and where macOS allows it), not text |

## Safety (SAFE)
| ID | P | Requirement |
|---|---|---|
| SAFE-01 | P0 | Read-only connection flag (`default_transaction_read_only`; editing UI disabled). A guard rail, not a security boundary |
| SAFE-02 | P0 | Prod connections are visibly coloured and default to manual commit |
| SAFE-03 | P0 | Confirm UPDATE/DELETE without WHERE and destructive DDL everywhere, and every write on prod |

## DDL UI (DDL), least important
| ID | P | Requirement |
|---|---|---|
| DDL-01 | P2 | Create/alter/drop schema, table, column, index with SQL preview |
| DDL-02 | P1 | Rename, drop and truncate from an object's menu: exact SQL, asked first, CASCADE only when ticked, only on the very object that was picked, a column by its number (checked in the statement's own transaction), inheriting tables, partitions and those that TRUNCATE CASCADE empties named and agreed to, no table or column removed by CASCADE that is not named, earlier work in an open transaction kept when it fails or is stopped, nothing on read-only connections or sessions |
| DDL-03 | P1 | Analyze, vacuum, reindex, refresh materialized view: a refresh only of the view that was picked; stoppable, never inside a transaction that would refuse them |
| DDL-04 | P1 | Edit in Structure: rename a column, change its type, NOT NULL and default, add and drop columns and indexes. Exact SQL first, in a transaction, CASCADE only when ticked, only from a view loaded on this connection and server, with DDL-02's guards; the partitions and heirs that change with it named, an index only on the columns that were shown |

## Performance budgets (PERF)
Measured on the 300-schema / 6000-table fixture, release build, local server.

| ID | P | Budget |
|---|---|---|
| PERF-01 | P0 | Connect to usable sidebar < 300 ms |
| PERF-02 | P0 | Expand schema < 100 ms; table search < 150 ms |
| PERF-03 | P0 | Grid scroll frame build < 4 ms |
| PERF-04 | P0 | Open a 300-row table page < 200 ms |
| PERF-05 | P0 | Catalog queries issued on connect do not grow with schema count |
| PERF-06 | P1 | Idle memory < 200 MB with 3 windows; idle CPU ~0 |

## Not doing (for now)
Other databases, ER diagrams, user/role admin, AI features, sync, plugins.
