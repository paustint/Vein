# Status

What is true of `main` now: what has not been proven, what is known not to work, what comes next. Not a history.
Change a line only when your work makes it untrue, and put a new one beside those it belongs with, not at the end.

**Phase:** feature-complete for most of the spec; built and used on a Mac by its owner.

## Works
The app (`pkg/dbx`) over real Postgres: connect, lazy catalog on 300 schemas, paging grid with filters and sort, staged edits
with preview and conflict detection, transactions, scratch SQL files, completion, EXPLAIN, import and export, pg_dump and restore,
Structure and DDL, multiple windows, restore after restart. [ROADMAP.md](ROADMAP.md) has it by requirement, each ticked one with tests.

## Not proven
- Releasing: signing in CI, notarisation, publishing, the cask, and `scripts/release.sh` past its first question (RELEASING.md).
- Why Browse… hung on the Mac. The panel no longer blocks the main thread, and a stall is logged with a stack sample; see `MAC.md`.
- The system chords (WIN-11), the new file panels, the Help menu's log entries and the Keychain refusals: written on Linux, their Objective-C only checked against stub headers.
- On macOS (window buttons, sidebar scrolling, repaint on resize, Browse… and saved passwords are confirmed): the renamed Find… menu item, IME, clipboard, native quit/close,
  finding Homebrew `pg_dump`, `cmd-/`, `cmd-,`, `cmd-+` and `cmd-1`…`cmd-9` past the native menu, sideways trackpad scrolling in the editor. `shim.c` uses pthreads and `poll`. See `MAC.md`.
- The Browse… panels for the SSH key, the certificate and the saved-query folder; a key with a passphrase through the macOS agent.
- That macOS or a sync service (iCloud, Dropbox) does not touch a file's attributes while it is imported: that would end the import with nothing saved.
- After sleep, or on another network: that a dead session is noticed (within about 70 seconds), and that `ssh` ends a dead tunnel (within about 45).
- Light: the native title bar, and how the colours look on a real display. Dragging tabs with a trackpad.
- In the real app, tests and headless renders aside: picking a foreign key and the preview of its row, dragging queries between folders,
  dropping files on a window, the highlight of selected SQL in a dialog, confirmations leaving the status bar, the fixes of the review of 2027-01-01.
- Trackpad scrolling in the lists of columns, history and names.
- The right-click menus on a real Mac: two-finger and ctrl-click are tested as the events macOS is documented to send.
- `pkg/dbx/main.blood`: only delivery, launch and quitting have tests; Keychain and clipboard do not.
- TLS and SSH are tested against local throwaway servers only (`pg-test.sh start-tls`, `ssh-test.sh`).
- Memory: one window measured 207 MB peak on Linux with a software GPU, over the 200 MB budget.
  About half is the software renderer. Measure on the Mac.

## Known limits
- The tests use fixed ports (54329 to 54331), so only one checkout can run `check.sh` at a time.
- On the Mac: a restore test in `review9_tests` fails now and then, and four dump/restore tests fail when `pg_dump` is version 19.
- Foreign-key previews of extension types keep the search path's operators.
- Deferred by the review of 2027-01-01, each its own change: rows of an inheritance child that share a key, key text that depends on DateStyle, a column's type modifier at Apply, the Keychain account string, secrets in `options` and startup SQL, exports that race for one file, and a query past its row cap that is read to the end.
- Query export streams the full result only for a single read-only statement; otherwise the rows kept.
- A table export without a sort has no `ORDER BY`.
- In manual commit, `commit; delete ...` run as one batch autocommits the delete (production asks first).
- Rows are copied out of libpq whole (ARCHITECTURE says they should be lazy).
- Restoring a `.sql` file that has its own BEGIN/COMMIT is refused, with nothing saved. One that runs ROLLBACK and then
  commits cannot be undone; the app says so. The restore needs the right to make temporary tables.
- A row changed since it was selected, by an apply too, is no longer selected after the reload.
- Restore does not bring back window position (size, filters, sort and WHERE do come back).
- A connection's startup SQL is saved as typed, including any password in it.
- Sorting and filtering a result cover the rows held (1,000 at most); Export ignores both.
- A statement already sent that waits for a lock keeps the session busy: other tables cannot load until it ends or is stopped. The band over the tab says so. Only opening a table looks for the lock first.
- Structure gives up on a locked table after a second and says so.
- The SSH port and key of the form are for the last host, not for the jump hosts on the way. A key with a passphrase must be in the agent.
- A COPY import needs PL/pgSQL for its checks, which the log does not show. A record of the file may have 64 MB. Changing the file's attributes after the preview, not only its text, asks for a new one.
- A COPY import does not say which row broke a constraint that is checked at the end. JSON files are always staged, up to 64 MB.
- Appearance is Dark or Light: the toolkit cannot read the system's setting (DECISIONS 119).
- Structure changes one thing at a time, and only from a view read on the present connection. In an open transaction it shows the old structure until that ends (DECISIONS 118).
- An error in the status bar stays when another tab is chosen.
- The record sidebar has no picker for a foreign key, and the grid shows no related columns.
- Text size covers the grid and the editor, not the sidebar, menus or the value viewer.
- `cmd-P` does not find tables in system schemas.
- `cmd-S` in a query tab whose save failed or conflicts says nothing: the bar over the editor has the buttons.
- In manual commit every query opens a transaction, a plain SELECT too, and it stays open until Commit or Roll back (DECISIONS 42).
- A conflict cannot say whether the row at the key is the same one updated or another one (DECISIONS 43).
- Find marks and steps through the first 10,000 matches; Replace all takes every one.
- A restore stopped at the very moment it commits may have been saved; the message says so.
- When a connection is lost, a SELECT that calls a function Vein does not know is said to be UNKNOWN too, since the function may write;
  one through a view that writes is not, since the text does not show it (DECISIONS 50).
- Stop on `…; commit` in one batch can still reach it while it commits; the server then says which of the two happened.
- Vacuum, analyze and reindex check which table a name means before they are sent, not under a lock (DECISIONS 62).
- In a REPEATABLE READ or SERIALIZABLE transaction, or where that is the default, the menus' rename, drop, truncate and column changes are refused, with what to do instead (DECISIONS 79).
- Dropping, truncating, renaming and refreshing by oid needs PL/pgSQL. Whoever may drop a table only as the owner of its schema, or an owner who took
  their own rights away, is refused the lock: type the statement in a query tab. Typed names are looked up on Run and held to, and refused where partitions or heirs would change with them (DECISIONS 122).
- Which server and database it is, is asked once for each connection, not with every list read. A role denied `pg_control_system()` has it told by the server's start time: after a
  restart behind a pooler, connect again. Denied that too, guarded changes and COPY imports are refused (DECISIONS 124).
- CASCADE is refused when it would remove a table or column the dialog does not name (DECISIONS 121). Views, functions, sequences and types it takes are not listed.
- An aggregate's definition does not open, nor is there a menu entry to drop one, a sequence or a type.
- Choosing a menu entry by dragging with the button held from the first press does not work: release, then click.
- Left from the usability audit: the same scratch file open in two windows is only checked when its tab is switched to or on cmd-R.
- WHERE history written before the password filter existed is not scrubbed.

- An export or import that keeps the values of a `GENERATED ALWAYS` identity does not move its sequence (it says so).
- CSV is written as it is: a spreadsheet may take a text that begins with `=` for a formula.
- Which SSL mode a session really negotiated is not shown, and connections saved before keep the mode they had.
- pg_dump and friends older than 16 do not know `sslrootcert=system`; no test covers what they are told where no certificate is named.
- Large cells and wide sparse JSON files have no memory limit. See the Outcome of the bug hunt for the hardening left open.

## Next
1. One table in two tabs, the last of the gaps list (ROADMAP M8).
2. Whatever daily use turns up.

## Waiting on the user
- A new build on the Mac, the last five boxes of `MAC.md`, and `app.log` if Browse… still hangs.
