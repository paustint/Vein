# Decision log (append only; supersede, do not rewrite)

| # | Date | Decision | Why | Revisit if |
|---|---|---|---|---|
| 1 | 2026-12-29 | Blood 0.0.26, pinned | User wants to try it; POCs pass | a blocker with no workaround |
| 2 | 2026-12-29 | libpq via a C shim, not `pkg/pg` | pg: IPv4 only, no MD5/verify-ca/sslrootcert, TLS 1.3 only and unaudited, no cancel API. libpq POC passed | libpq packaging on macOS proves painful |
| 3 | 2026-12-29 | Single thread, non-blocking libpq, fd wake | No thread-safety issues; same code path testable | CPU work (large import) stalls UI |
| 4 | 2026-12-29 | update/draw pure, I/O as Effect values | Headless testability; callbacks cannot declare `needs` anyway | never |
| 5 | 2026-12-29 | Own grid and SQL editor widgets | No data grid, no horizontal scroll, built-in fields are single-line | upstream ships them |
| 6 | 2026-12-29 | Test at `ui.Scene` level | Headless `Runner` still needs Linux window headers | headers installed everywhere |
| 7 | 2026-12-29 | Lazy catalog with server-side search | 3-21 ms on 300 schemas; core complaint about Postico | |
| 8 | 2026-12-29 | App is called `dbx` for now | A placeholder so there is a binary name and config folder; the user has not chosen | the user names it |
| 9 | 2026-12-29 | `ui` has no password field: the form shows bullets and maps edits back (`model/secret.blood`) | A plaintext password showed up in a screenshot | upstream adds a secure field |
| 10 | 2026-12-29 | Apply runs one statement per row, each must affect exactly one row, inside BEGIN or a SAVEPOINT | Conflicts and bad keys roll back everything | large batches are too slow |
| 11 | 2026-12-29 | Code review by a second agent before any real database use | It found 28 data-safety bugs that 164 passing tests had missed | |
| 12 | 2026-12-29 | A query's full export runs the same single read again, read-only and row by row; statements that may write are never re-run | Exports everything without rewriting the user's SQL | the app keeps a server cursor |
| 13 | 2026-12-29 | SSH tunnel is a system `ssh -L` child per window, watched by a shell that ends it with the app | Uses ~/.ssh/config and the agent; nothing user-typed is parsed by a shell | `std` gains long-running child processes |
| 14 | 2026-12-29 | Autocomplete is asked for (cmd-J), from what has been loaded only | No queries while typing; the editor has no popup hook | the editor supports inline popups |
| 15 | 2026-12-29 | Supersedes 14 in part: while typing, a one-line strip under the editor offers prefix matches from what is loaded; it never takes focus. cmd-J still opens the list that takes Enter | Enter, Tab and arrows must stay the editor's; no query per keystroke | the editor supports inline popups |
| 16 | 2026-12-29 | The session file keeps each table's filters, sort and applied WHERE, and the window's size (not position) | Restart brings the view back; these may contain data values, never passwords | `ui` reports window position, or values in the file are unwanted |
| 17 | 2026-12-29 | The app is named Vein (supersedes #8) | The user's choice; pairs with Blood | |
| 18 | 2026-12-29 | Nothing is sent on a connection while a cancel request is on its way; guards and BEGIN/COMMIT/ROLLBACK are never cancelled; what belongs in a transaction is not sent when none is open | A late cancel must not hit a later statement, nor a failed BEGIN leave a write to commit by itself. PostgreSQL itself only; a pooler may forward cancels later | libpq's async cancel (17) is the minimum |
| 19 | 2026-12-29 | An apply asks the session itself, inside its transaction, which server and database it is on; rows whose server was never known are only written by the connection that read them | Behind a pooler or DNS name two connections may reach different servers | |
| 20 | 2026-12-29 | Read-only connections refuse what plainly writes in the app as well, and say so when the server did not take the setting | A pooler may drop `options` | |
| 21 | 2026-12-29 | A named root certificate file that is missing refuses the connection | libpq skips verification without a word under `require` | |
| 22 | 2026-12-29 | Restoring a `.sql` file runs psql under `\restrict` with a random key, after taking out the pair pg_dump wrote; a psql without it refuses the file | `\!` in a dump would run programs with the password in the environment; only psql's own lexer can tell a command from text | minimum psql: 17.6, 16.10, 15.14, 14.19, 13.22 |
| 23 | 2026-12-29 | Every scratch save is answered, and closing a tab, a window or the app waits for the answer | An edit and a close in one turn lost a save that failed | |
| 24 | 2026-12-29 | Deleting a bullet from a masked secret clears it | Which character went cannot be told, and a wrong guess is invisible | `ui` adds a secure field |
| 25 | 2026-12-29 | The grid's selection and open editor are bound to row identity (key and table, or a new row's own number) and column name, not to places; when the exact rows are gone, or others are among them, nothing is selected | A place reused after an undo, a delete or a reload deleted and edited other rows | rows without a key become editable |
| 26 | 2026-12-29 | Pasting rows takes only the columns that were copied and visible, NULL included, and names what it leaves out; rows that would be defaults alone are refused | Hidden values and empty rows were inserted unseen | |
| 27 | 2026-12-29 | Colours, sizes and icons come from `pkg/theme` alone; icons are Lucide paths turned into strokes by `scripts/icons.py`, not SF Symbols | One look on every platform, testable headless; ISC licence is beside them | a native look is wanted |
| 28 | 2026-12-29 | Fonts are the system's; none is bundled | `ui` has no clean way to ship one | it gets one |
| 29 | 2026-12-29 | The binary, folders, Keychain service and `application_name` are Vein; the package stays `dbx`. Old folders and Keychain items move on first use, never over new ones | Nobody loses saved connections or queries | |
| 30 | 2026-12-29 | Staged changes carry the table's OID and their columns' attnum and type. The apply takes ACCESS SHARE on the table, compares, then writes; each write must come from that OID | Names can come to mean another table or column between Review and Apply | |
| 31 | 2026-12-29 | Extends 22: psql runs a restore with autocommit off under a deferred constraint that only the app's last statement satisfies; the pg_dump pair is cut by byte position | `--single-transaction` does not survive a COMMIT in the file, and filtering lines changed data. SQL is not parsed | psql gains a mode that refuses transaction control |
| 32 | 2026-12-29 | Extends 25: xmin is part of a row's identity | A key can be reused | |
| 33 | 2026-12-29 | Supersedes 26 in part: a paste reads the clipboard text only. Empty field = NULL (the default where the column takes no NULL), `""` = empty text; columns that hold only defaults are left out of a copied new row | Equal text must mean equal rows; `ui` has no clipboard change count | it gets one |
| 34 | 2026-12-29 | An open cell draft is staged by any act not listed as harmless | A list of the harmful ones kept missing some | |
| 35 | 2026-12-29 | Review and Confirm wrap SQL to the sheet and show it in the editor's colours; the text run and copied is untouched | A guard or a `drop` past the right edge was easy to miss | |
| 36 | 2026-12-29 | Commit mode has an up-down mark, not ▾: a click changes it, no menu opens | A ▾ promises a list | there is a third mode |
| 37 | 2026-12-29 | Columns hides with cmd-Return; the palette and the schema filter keep cmd-Backspace for hiding a schema | In a text field cmd-Backspace deletes to the line's start. In the other two it was in use already and is written at the palette's foot | |
| 38 | 2026-12-29 | **Withdrawn, see 42.** In manual commit, one statement that plainly reads (no unknown function, no row lock) runs in `BEGIN READ ONLY … ROLLBACK` instead of opening a transaction. It is never retried another way | A forgotten SELECT held a transaction open on production. The text check decides only which way to go; the server is what refuses a write hidden in a view | functions' volatility is read from the catalog |
| 39 | 2026-12-29 | Tab takes the first name offered; Enter stays the editor's | Every SQL client does so, and the names are only there after typing part of one | |
| 40 | 2026-12-29 | Extended by 43. Keep mine moves the staged row to the `xmin` that was shown beside it and writes nothing; the apply checks it like any other | Never write over a version nobody saw | |
| 41 | 2026-12-29 | Overwriting a changed scratch file reads it first and replaces only what was read | The same, for files | |
| 42 | 2026-12-29 | Withdraws 38: in manual commit every statement runs in the user's transaction, a SELECT too | The text cannot say what a view, operator or function does. The hidden rollback undid settings and temporary rows, and kept session locks behind an "Idle" | a read-only run is offered as an explicit choice that states its rollback |
| 43 | 2026-12-29 | Extends 40: after a conflict the whole row at the key is shown, and the only way to aim an edit at it is a button that says it may be another record | PostgreSQL does not tell an updated row from one inserted under a reused key | |
| 44 | 2026-12-29 | In the cell editor nothing typed over NULL is no change; empty text is a button of its own. The grid and the record sidebar already took it so | Undo then Save turned NULL into '' | |
| 45 | 2026-12-29 | A Stop is repeated (0.25 s, then doubling, 7 times at most) while the statement goes on; nothing else is sent on the connection meanwhile | The server ignores a cancel that comes before the statement has begun, and does not say so | |
| 46 | 2026-12-29 | Stopping a dump or restore interrupts the program, and ends it by force only when it takes no notice for 4 s | The interrupt makes it cancel its own statement on the server | |
