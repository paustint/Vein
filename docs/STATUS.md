# Status  (rewrite this at the end of every session; keep it short)

**Phase:** feature-complete for most of the spec, redesigned; built and opened on a Mac by its owner, developed headless on Linux.
**Last updated:** 2027-01-02

## Works (741 tests)
The app (`pkg/dbx`) over real Postgres: connect, lazy catalog on 300 schemas, paging grid with
filters and sort, staged edits with preview and conflict detection, transactions, scratch SQL
files, find/replace, completion, EXPLAIN, a multi-line cell editor, conflicts settled per row, copy special, import/export, pg_dump, table DDL, multiple windows,
restore after restart. The editor lights what Run would send, and the log can be resized. Requests from the first good Mac run are in
`FEEDBACK-2026-12-30.md`, all done: right-click menus with New, definitions in a query tab, refresh of one schema, drop/truncate/rename by
oid and maintenance are the latest (`pkg/app/context.blood`, tests in `testkit/context_tests.blood`). The first gaps a Postico user would feel are closed as well (ROADMAP M8, tests in `testkit/daily_tests.blood`): completion that looks names up,
a database switcher, sorting and filtering results, single-value paste, foreign-key arrows, tabs by number. So are most of the rest: a full Structure view, OR and any-column filters edited in place,
Referenced by, redo and revert, Settings (`pkg/app/settings.blood`) and a record sidebar that resizes and edits several lines. The look is `spec/DESIGN.md`, built from `pkg/theme` and `pkg/app/look.blood`. Release budgets on the fixture: sidebar 12 ms, expand 1 ms, search 9 ms,
300-row page 4 ms. Two code reviews found 40 problems; all are fixed with tests (`REVIEW-2026-12-29.md`).
Later review rounds are in the same file and in `reviews/`; the second Codex review's 14 findings are fixed (tests V1..V15), and so are the three of the fourth
(`reviews/2026-12-29-codex-fourth.md`)
and the five of the fifth (`reviews/2026-12-29-codex-fifth.md`, tests in `testkit/review8_tests.blood`)
and the three of the sixth (`reviews/2026-12-29-codex-sixth.md`, tests in `testkit/review9_tests.blood`). The 14 of the bug hunt are fixed too, with most of its security recheck (`reviews/2026-12-30-codex-bug-hunt.md`, Outcome at its end; tests in `testkit/review10_tests.blood`),
and so are the ten of the review of those fixes (`reviews/2026-12-30-codex-fix-review.md`, tests in `testkit/review11_tests.blood`).
The six of the guard review are fixed as well (`reviews/2026-12-30-codex-guard-review.md`, tests in `testkit/review13_tests.blood`).
The eight of the review of the Postico batch are fixed too (`reviews/2026-12-30-codex-features-review.md`, tests in `testkit/review14_tests.blood`).
Both reviews of the batch after that, 18 findings, are fixed (`reviews/2026-12-30-codex-batch-two-review.md`, `reviews/2026-12-30-antigravity-daily-hunt.md`, tests in `testkit/review15_tests.blood`).
The six of the review of those fixes are fixed too (`reviews/2026-12-30-codex-fixes-review.md`, tests in `testkit/review16_tests.blood`).
The seven of the review of the COPY import and the lock waits are fixed too, with four more found beside them (`reviews/2026-12-30-codex-batch-three-review.md`, tests in `testkit/review17_tests.blood`).
The five of the review of those are fixed as well (`reviews/2026-12-30-codex-import-fixes-review.md`, tests F1 to F5, most in `testkit/review18_tests.blood`).
The six of the review of editing in Structure are fixed as well, with five more found in the other dialogs (`reviews/2026-12-30-codex-structure-review.md`, tests S1 to S9, most in `testkit/review19_tests.blood`).
The five of the review of those fixes are fixed too (`reviews/2026-12-30-codex-ddl-fixes-review.md`, tests in `testkit/review20_tests.blood`).
Newest: confirmations and passing refusals leave the status bar after five seconds, errors stay (WIN-19, `pkg/app/status.blood`), not looked at in the real app. Before it: Reveal in sidebar on a table tab's menu and in the palette (WIN-06, tests in `testkit/context_tests.blood`).
Before it: the record sidebar can show the row that the selected cell references (DATA-20, `related_panel` in `pkg/app/refs.blood`, tests in `testkit/related_tests.blood`). Before that: rows to pick a foreign key from and a preview of the referenced row (`pkg/app/refs.blood`, `pkg/model/refs.blood`), queries dragged between folders and renamed by double click, results that can be closed, completion of names that need quotes, and DDL without the NOT NULL constraints of Postgres 18 (tests in `testkit/related_tests.blood`). Looked at in headless renders, dragging only in tests. Open: related columns inside the grid; the picker in the record sidebar. Before that: a review of the whole codebase by three reviewers (`tmp/reviews/20270101-140139-code-review-summary.md`, tests W1 to W4 in `testkit/review21_tests.blood` and T1 to T3 in `sqltext`): 36 of 60 findings fixed, the rest decided against or deferred there. Not looked at in the real app. Before that: selected SQL in a dialog has a visible highlight and keeps its syntax colours (`viewer.blood`), not yet looked at in the real app. Before that: read text can be selected and copied (WIN-18, `select.blood`). Open on macOS: an error in the status bar stays across tabs. Before that: .sql files open from Finder, and .sql, .csv, .tsv and .json files can be dropped on a window (`vendor/patches/0003`, `host/open.blood`). Drag and drop is not checked by hand. Before that: cmd-[ and cmd-] go back and forward through the tabs that were in front (`Win.back`, `visited` in `update.blood`). Before that: what came back from the second evening on the Mac (tests in `testkit/feedback_tests.blood`): totals in the pager, centred dialogs, show and save password, drafts of the
connection form, refresh icons, copyable errors, rows for tables without a key, real causes of file errors, a log of the app, file panels that do not block, system chords,
and every text rewritten to the rules in CLAUDE.md.
Before that: a new connection to another machine starts at `verify-full` (one on this machine at `prefer`), checked against the system's
authorities where no root certificate is named; the CSV delimiter is told from the first records. Before that: the import dialog maps columns in a table with a searchable list and previews 100 rows in the grid. Before that: columns and indexes changed from Structure (`pkg/app/structure.blood`, `ddl.blood`), tabs that can be dragged, and a light set of colours beside the dark one (`theme.Colors`; `VEIN_LIGHT=1` for screenshots).
Before that: SSH port and key file in the form, value lists for boolean, enum and date cells (`pkg/app/values.blood`), waiting for locks out loud (`pkg/app/locks.blood`)
and CSV files of any size straight into a table with COPY (`pkg/app/copy_in.blood`, `pkg/runtime/import.blood`, `pkg/sqltext/csv_copy.blood`).
The usability audit (`reviews/2026-12-29-antigravity-usability.md`) is worked through but for what is listed below.
The tests no longer fail now and then: one of the causes was a real race, a Stop lost when it reached the server before the statement had begun (now sent again).

`scripts/release.sh` starts a release on GitHub Actions and follows it (RELEASING.md). Next: merge PR #13 and release v0.1.0.
`scripts/check.sh` runs the test files in groups at once and passes on macOS, in about two minutes; `--quick` runs the tests of what changed in seconds (TESTING.md).

## Not proven
- Releasing: signing in CI, notarisation, publishing, the cask, and `scripts/release.sh` past its first question.
- Why Browse… hung on the Mac. The panel no longer blocks the main thread, and a stall is logged with a stack sample; see `MAC.md`.
- The system chords (WIN-11), the new file panels, the Help menu's log entries and the Keychain refusals: written on Linux, their Objective-C only checked against stub headers.
- On macOS (window buttons, sidebar scrolling, repaint on resize, Browse… and saved passwords are confirmed): the renamed Find… menu item, IME, clipboard, native quit/close,
  finding Homebrew `pg_dump`, `cmd-/`, `cmd-,`, `cmd-+` and `cmd-1`…`cmd-9` past the native menu, sideways trackpad scrolling in the editor. `shim.c` uses pthreads and `poll`. See `MAC.md`.
- The Browse… panels for the SSH key, the certificate and the saved-query folder; a key with a passphrase through the macOS agent.
- That macOS or a sync service (iCloud, Dropbox) does not touch a file's attributes while it is imported: that would end the import with nothing saved.
- After sleep, or on another network: that a dead session is noticed (within about 70 seconds), and that `ssh` ends a dead tunnel (within about 45).
- Light: the native title bar, and how the colours look on a real display. Dragging tabs with a trackpad.
- Trackpad scrolling in the lists of columns, history and names.
- The right-click menus on a real Mac: two-finger and ctrl-click are tested as the events macOS is documented to send.
- `pkg/dbx/main.blood`: only delivery, launch and quitting have tests; Keychain and clipboard do not.
- TLS and SSH are tested against local throwaway servers only (`pg-test.sh start-tls`, `ssh-test.sh`).
- Memory: one window measured 207 MB peak on Linux with a software GPU, over the 200 MB budget.
  About half is the software renderer. Measure on the Mac.

## Known limits
- The tests use fixed ports (54329 to 54331), so only one checkout can run `check.sh` at a time.
- On the Mac: a restore test in `review9_tests` fails now and then, and four dump/restore tests fail when `pg_dump` is version 19.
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

## Security audit of 2027-01-01
All 28 deepsec findings are fixed (tests in `testkit/review22_tests.blood` and beside the code). Copy DDL now keeps view options, row-level security and policies. Foreign-key previews of extension types keep the search path's operators.

## Next
1. One table in two tabs, the last of the gaps list (ROADMAP M8).
2. Whatever daily use turns up.

## Waiting on the user
- A new build on the Mac, the last five boxes of `MAC.md`, and `app.log` if Browse… still hangs.
