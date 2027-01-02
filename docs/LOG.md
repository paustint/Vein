# Session log (append, newest last; a few lines each)

## 2026-12-29 planning
Installed Blood 0.0.26. Researched competitors. Built 4 POCs. Wrote spec, architecture,
testing strategy and roadmap. Found: `pkg/pg` unsuitable (see DECISIONS #2); ui lacks grid,
horizontal scroll, multi-line field and custom native menus.

## 2026-12-29 build
Built the app (dbcore, pq, runtime, sqltext, model, editor, grid, app, host, testkit, dbx, perf).
Agents added features, measured PERF, and reviewed the code: 28 data-safety bugs found and fixed.
Second feature pass closed most remaining spec IDs. Fixed: a failed restore left tabs "Loading" with
no way to enter a password. Nothing run on macOS; nothing committed.
Later the same day: remaining spec IDs tested on Linux (TLS, real sshd, pg_restore, completion
while typing, keyboard access), second review's 11 findings fixed, 243 tests. Opus review started.

## 2026-12-29 redesign
New look per `spec/DESIGN.md`: `pkg/theme`, connect screen, title bar, tabs, toolbar with overflow menu, filter
row and chips, pending bar, status bar, dialogs as sheets, empty states. Test connection (CONN-08) and
Cancel. Renamed to Vein with migration. Merged with the wrong-row safety work. Found on the way: the
grid's selection, cursor and staged colours had never been painted; they are now.

## 2026-12-29 second Codex review
Fixed all 14 findings, P1 first, with the probes turned into tests V1..V15. Staged changes are bound to table OID and
column numbers and checked under a lock in the apply. Restores commit once, at the end, and change no byte. Paste goes by
the clipboard's text alone. cmd-click picks rows. Found on the way: a page that failed because its key column was gone never
read the table again; after an apply the grid had lost the keyboard; psql stops silently at a lone `;` after COPY data.

## 2026-12-29 design polish
Worked through the 15 items of `reviews/2026-12-29-antigravity-design.md`: centred connect form, wrapped and coloured SQL in
Review, bars on their own ground, draggable split, Structure toolbar, sidebar footer, menus and palette that close on a press
outside, Columns as a list under its button, record sidebar with types, NULL and row steps, a log that scrolls and opens.
Elapsed time beside Stop. New: `app/viewer.blood`, `app/scroller.blood`, `testkit/polish_tests.blood`. Not followed: see DECISIONS 36, 37.

## 2026-12-29 usability audit and fourth Codex review
Fixed first: a record-sidebar field kept its undo across rows and could write one row's value into another (fields are keyed by
row now, and the act checks the row). Tabs and CR inside literals are marked in Review; generated columns take no edits. New: cell
editor, find/replace, conflicts settled per row, Browse… with the system's panels, separator and mapping list in Import, plain reads
that leave no transaction in manual commit, overwrite for a file changed on disk, Tab takes the offered name, sidebar folds (cmd-\).
cmd-R reads columns and keys again; following a key keeps other tabs' filters. Tests in `testkit/usability_tests.blood`.

## 2026-12-29 fifth Codex review
Fixed all five. A conflict shows the whole row at the key and changes it only by a button that says it may be another record; typing and
undoing over NULL is no change; the read-only wrapper for manual commit is gone, with `sqltext/plain_read.blood`; Replace all is one editor
act that keeps every other line ending and has no limit. Found on the way: undo in a text with mixed line endings gave the lines
it brought back the wrong ones, and loading a text kept the old text's endings. Tests in `testkit/review8_tests.blood`.

## 2026-12-29 flaky tests, and what was left of the usability audit
The flakes had four causes. A real race: PostgreSQL ignores a cancel that arrives before it has begun the statement, so a quick Stop
could be lost and the query run on; the driver repeats it until the statement ends, and twice on disconnect (test holds a backend still
with SIGSTOP to force it). Tunnel ports were picked from the range the system hands out itself; now below it. A test connected to
`template1`, which makes every `create database` beside it fail. Speed tests judged a busy machine; they take the best run now, and hold the
release budget only in release. `check.sh` allows 90 s a test and lets one suite run at a time; `pg-test.sh` starts the server with
`fsync=off` (from its next start). Proof: 4 suite runs beside 24 busy loops and 4 on a quiet machine, 421 of 421 each time.
New: Stop and Hide for dump and restore, progress and Stop in the pending bar, names offered under the word, sidebar resizes and
remembers, Copy plan, screenshots in the README (`scripts/shots.sh`).

## 2026-12-29 sixth Codex review
Fixed all three. What is transaction control is decided in one place now (`sqltext.tx_controls`), by words, so `COMMIT;`, `END` or one with comments is
never cancelled, by Stop or by disconnecting; one whose answer is lost says UNKNOWN. When every repeated Stop was in vain, or none could be
delivered, a bar says that the statement may still be running and offers Stop again and Disconnect; the driver no longer closes the connection itself,
and Disconnect asks first when a transaction is open. A dump or restore that fails or is stopped while hidden keeps its output and its warning.
Found on the way: Disconnect refused with "commit or roll back first" while a statement that would not stop made both impossible; the apply's
checks could not be stopped while they waited for a lock; `COMMIT AND NO CHAIN` was taken to leave the transaction open.
Tests in `testkit/review9_tests.blood`.

## 2026-12-30 writes whose answer never came
Any statement that may write outside a transaction and whose connection is lost or closed before its answer now says UNKNOWN whether it was saved, in the
tab and the status bar: typed SQL, Run all, DDL (whose dialog closes with the connection), startup SQL. The grid's apply and imports already did for their
commit; before it they say Not saved. Restores tell the two apart. The driver answers what was still queued with "Not sent". Found on the way: what a
failed restore means stood below its output, out of sight when that was long; it comes first now. Tests in `testkit/review9_tests.blood`.

## 2026-12-30: seventh review

Leaving (disconnect, close, quit) now asks while a batch that opens its own transaction is
running. Two other findings are kept as limits; see reviews/2026-12-29-codex-seventh.md.

## 2026-12-30 mac-app.sh stopped on the icon licence
It looked in `assets/icons/`, which does not exist; the Lucide licence is `pkg/theme/LUCIDE-LICENSE`, and that is what gets bundled now.
`scripts/mac-app-test.sh` passes and the built app starts. The full `scripts/check.sh` was not run.

## 2026-12-30 feedback: editor and log
The statement Run would send is highlighted (SQL-12), and the statement log resizes and remembers its height (LOG-04). A test presses every
column of a text with comments, a dollar-quoted body and several statements on a line, reads the lit text off the paint, runs, and compares.
Found on the way: the editor could push its results out of sight when the log took the room below; it now gives way. Statement places and
colours come from one pass over the text; moving the caret in a 1.4 MB file takes 0.5 ms to a built frame (release).
`VEIN_SELECT=5-20` selects a range for screenshots. Tests in `testkit/target_tests.blood` and `perf/budget_tests.blood`.

## 2026-12-30 the bug hunt
All 14 findings of `reviews/2026-12-30-codex-bug-hunt.md` were real and are fixed, with most of its security recheck; its Outcome section lists each.
The worst: a dump could replace another file unasked, Run at the caret could run what follows a function named `begin`, deleting a file lost another
window's only copy, a failed page was skipped, and Copy as UPDATE set a key nobody chose. Enter and a double click now open long and JSON values that
cannot be edited, and the text of a review, a warning or a value has the keyboard when it opens. Found on the way: after Copy special the keyboard was
nowhere; an export lost its settings between the app and the driver. Tests in `testkit/review10_tests.blood`; all but the two white-box ones at its end were run against the code
before the fixes, and failed there.

## 2026-12-30 feedback: menus, New, refresh, definitions
Right-click menus (WIN-06) for rows, headers, schemas, tables, routines, tabs and query files, in `pkg/app/context.blood`. The New group and its templates
(CAT-09), definitions in a query tab (CAT-10), refresh of one schema or the list (CAT-11), rename/drop/truncate by oid (DDL-02) and maintenance (DDL-03).
The right-click no longer opens Copy special; cmd-shift-C does. The lists are read again after a CREATE, ALTER or DROP typed in a query tab, once it is
committed. Found on the way: answers from the database were addressed to no window, so the focus they set was lost. `VEIN_SHOW=menu-row` (`header`, `table`,
`schema`, `function`, `more`, `drop`) draws them for screenshots. Tests in `testkit/context_tests.blood`.

## 2026-12-30 the review of the bug hunt's fixes
All ten findings of `reviews/2026-12-30-codex-fix-review.md` were real when written; the tenth was half fixed already. Its Outcome section lists each. The
worst: a label named `case` sent the next statement along with a function, an old delete question removed another file, and saving a colour put an old password
back. Found on the way: the question about replacing an export had no keyboard, so Enter did nothing; a password the keychain refused was not offered again;
a connection deleted in one window and kept by another would have lost its password. The test harness now applies the focus that comes with an answer.
Tests in `testkit/review11_tests.blood`; each fix was taken out again to see its test fail.

## 2026-12-30 the review of the menus
All nine findings of `reviews/2026-12-30-codex-menu-review.md` were real; its Outcome section lists each. The worst: a table put in the place of the clicked
one between the check and the DROP was dropped, a tab still being looked up skipped the check, and TRUNCATE emptied inheriting tables unasked. Statements that
destroy or rename now go in a block that locks, compares the oid and undoes itself (`app/ddl_guard.blood`). `VEIN_SHOW=menu-truncate` draws its question.
Tests in `testkit/review12_tests.blood`; each fix was taken out again to see a test fail.

## 2026-12-30 what a Postico user would miss
The first part of `reviews/2026-12-30-antigravity-gaps.md`: comments, sideways scrolling and bracket pairs in the editor (SQL-13); completion of tables and columns
never opened, with a list the arrows move in (SQL-09); a database switcher and saved connections in new windows (CONN-09); sorting and filtering a result (SQL-14);
one value pasted into a cell (EDIT-11); arrows in foreign keys, with a choice (DATA-09); a count of selected rows (DATA-11); cmd-1 to cmd-9 (WIN-07).
Its first item (the viewer on read-only cells) had been fixed by the bug hunt. The doc drift it lists was checked against the code and corrected, the ROADMAP's
macOS statements too. Found on the way: `shop.` was read as a table named shop. Rendered headless and looked at: the grid's arrows, the connection menu, the
result's filter and the editor's bar. Tests in `testkit/daily_tests.blood` and `editor/editor_tests.blood`.

## 2026-12-30 the guard review
All six findings of `reviews/2026-12-30-codex-guard-review.md` were real; its Outcome lists each. Columns are held to their number, partitioned drops to the list that
was shown, renames to the schema as well as the name, a filled-in schema to the one the open table is in, and a refresh to the view that was picked. Schema changes in
an open transaction run under a savepoint, so a refusal, a Stop or a server error no longer costs the work before it. Tests G1..G6 in `testkit/review13_tests.blood`
and `runtime/driver_tests.blood`; the fixes were taken out one by one to see them fail.

## 2026-12-30 the review of the Postico batch
All eight findings of `reviews/2026-12-30-codex-features-review.md` were real; its Outcome lists each. The worst: a database whose name ends in a blank sent the startup SQL
to its neighbour, a late search changed what Return did in the palette, a restart could send a password down another SSH route, and a commented selection could still run its
first line. Tests F1..F8 in `testkit/review14_tests.blood`; the fixes were taken out one by one to see them fail. One run of the full suite failed the older test of a
statement that goes on after every Stop (`testkit/review9_tests.blood`); alone and in the next full run it passed. The cause was not looked for.

## 2026-12-30 the rest of the gaps
The test of a statement that goes on after every Stop failed under load because a cancel could land between two inner blocks of its loop, which really ended it: the test
was at fault. It passed 60 times out of 60 under 14 busy loops after the fix. Then, from the gaps list: Structure with triggers, comments, partitions and sizes; filters over
any column, with OR, edited in place, and with more operators; Referenced by; redo and revert; Settings; the record sidebar's width, in-place editor and EMPTY button.
Found on the way: Refresh with Structure open lost its indexes, an old answer about a structure could be taken for a new one, and a table under a lock hung the view.
Tests in `testkit/structure_tests`, `filter_tests`, `back_tests`, `redo_tests`, `settings_tests` and `record_tests`. Rendered headless and looked at: structure, chips,
settings, large text in grid and editor, the in-place editor.

## 2026-12-30 two reviews at once
All 18 findings of `reviews/2026-12-30-codex-batch-two-review.md` and `reviews/2026-12-30-antigravity-daily-hunt.md` were real; the Outcome of each says what was done. The
worst: a file's menu could delete a file of the same name in another folder, a row's menu could stage the deletion of another row, Stop in a waiting tab cancelled the
statement of another, and a connection that died while idle went on looking alive with its transaction. Tests in `testkit/review15_tests.blood`, `runtime/driver_tests.blood`
and `perf/budget_tests.blood`; they were run against the code before the fixes and failed there, but for two that the Outcome names. Changed on purpose in older tests: R14 (what Stop means), Return in the
completion tests, and the sockets watched while idle. Shortcuts for the page no longer work on the connect screen, so tests that pressed cmd-T there use the palette.

## 2026-12-30 keys, values, locks and COPY
All six findings of `reviews/2026-12-30-codex-fixes-review.md` were real; its Outcome lists each. Then five things from the gaps and limits lists: SSH port and key file
(CONN-10), lists of values for booleans, enums and dates (EDIT-13), waiting for a lock said and stoppable (DATA-17), the arrows into open schemas (CAT-05) with
Browse… for more paths (IO-06), and CSV straight into the table with COPY (IO-07). Found on the way: on a locked table only `pg_get_expr` on its defaults blocks the
catalog; libpq keeps a COPY error to itself until the end, so the shim watches for the server's answer; a file changed to one of the same length passed for the one
previewed, so its time counts too; a connection lost before the end of the file was said to be UNKNOWN when nothing can have been saved. The import dialog was
rendered headless and looked at. Tests in `testkit/route_tests`, `values_tests`, `locks_tests`, `browse_tests`, `copy_tests`, `runtime/driver_tests`,
`sqltext/csv_copy_tests` and `pq/shim_test.c`. Changed on purpose in older tests: A2 (the session is asked only when idle), CAT-03, and one that used a table lock to keep the session busy.

## 2026-12-30 the review of the COPY import
All seven findings of `reviews/2026-12-30-codex-batch-three-review.md` were real; its Outcome lists each, with four more found while looking the import over. The worst: a
stopped import could still be sent whole when the cancel failed, and a table that took over the name since the preview got the rows. Tests D1..D7, E1 and E2 in
`testkit/review17_tests.blood` and `sqltext/csv_copy_tests.blood`; the fixes were taken out one by one to see them fail.

## 2026-12-30 structure, tabs and light
All five findings of `reviews/2026-12-30-codex-import-fixes-review.md` were real; its Outcome lists each (tests F1 to F5, seen failing without the fixes). Then three from
the gaps list: editing in Structure (DDL-04), dragging tabs (WIN-09) and a light set of colours (WIN-10). Found on the way: a structure change in an open transaction left
the catalog's connection waiting for our own lock, so the view is read again when the transaction ends. Every colour now comes from `theme.Colors`; one test checks that a
light window paints nothing from outside the set, another the contrast of both sets. Rendered headless, light and dark, and looked at. Tests in
`testkit/review18_tests`, `structure_edit_tests`, `tab_tests`, `appearance_tests` and `theme/theme_tests`.

## 2026-12-30 the review of editing in Structure
All six findings of `reviews/2026-12-30-codex-structure-review.md` were real; its Outcome lists each, with five more found while going over the menus, the palette and the New
dialogs. The worst: a column dropped from a parent took it from a partition attached since the dialog opened, and CASCADE emptied or dropped what the dialog did not name.
Tests S1 to S9 in `testkit/review19_tests.blood` and `sqltext/token_tests.blood`, seen failing with the fixes taken out. `docs/art/query.png` was taken again: the hint under
the completions and the filter over the results had changed since.

## 2026-12-30 the review of the DDL fixes
All five findings of `reviews/2026-12-30-codex-ddl-fixes-review.md` were real; its Outcome lists each. The worst: TRUNCATE CASCADE could empty partitions the dialog did not
name, and a role denied `pg_control_system()` had its statements sent without any look at which database they reached. Found beside them: the palette's Rename and Drop schema
never compared the server. Tests T1 to T5 in `testkit/review20_tests.blood`, seen failing with the fixes taken out. Changed on purpose: R55 denies the start time as well, since
a server is now known by it.

## 2026-12-30 import mapping and preview as tables
The mapping is a bordered table; a press on the target cell opens a searchable list, and a column is skipped by its cross or cmd-Backspace. The preview is
the data grid with 100 rows instead of 8 lines of `name=value`. Tests in `testkit/spec_tests.blood`. Looked at with `--headless-render` on the Mac.
Full `blood test` on the Mac (PG 16 tools first on PATH): 677 of 679; `CAT-07` (fails without this change too) and `R`-restore-hidden in `review9_tests`
(passed one run, failed another) remain. With Homebrew's pg_dump 19 on PATH four dump/restore tests also fail.

## 2026-12-30 verified TLS for new remote connections, delimiter from more than one line
`model.default_sslmode`: `verify-full` for another machine, `prefer` for localhost and sockets; the form follows the host until a mode is picked, saved or
named by a URL. libpq and the pg tools get the system's authorities where there is no root file. The delimiter is the one the first 20 records agree on.
Full `blood test` (PG 16 first on PATH): 680 of 682; `CAT-06` and `CAT-07` fail without these changes too.

## 2026-12-30 feedback from the Mac, second round
Twenty points from daily use, tests in `testkit/feedback_tests.blood`: system chords (WIN-11), the pager's totals (DATA-18), centred dialogs (WIN-12), outlines, tooltips, contrast
and icon dots (WIN-13), copyable errors and visible refusals (WIN-14), show and save password with drafts (CONN-11, CONN-12), refresh icons (CAT-12), Browse… inside the field, causes of
file errors (IO-08), and an app log (LOG-05). Found on the way: the notice over the page was modal and took the grid's keyboard; a press lit every button on a row. The hang of Browse…
could not be reproduced here: the panel ran modally on the main thread, which is changed, and a watcher now logs a stall. All texts and the guide were rewritten to the new rules (WIN-15).
Changed on purpose in older tests: wording, EDIT-05, the ids of path fields, and two that now discard form edits before leaving a connection. Rendered headless and looked at.

## 2026-12-30 the two lines of work joined
The import tables, verified TLS and delimiter detection from the Mac, with the fixes above on top: the mapping and preview stand in the centred, scrolling dialog with the folder
icon in the path field. Saving a connection now fixes its SSL mode, as the entry on TLS says; the note under the SSL mode wraps, since it was cut off; a notice stays while the
pointer is over the preview. Two tests in `testkit/feedback_tests.blood`. Decisions 126 to 134 of the second line became 128 to 136.

## 2027-01-01 CAT-06 and CAT-07 on the Mac
Not the app: `Harness.hold` only stops waiting, and `tick` still hears what a local server has already answered, so the "held" reply could arrive during the
next click. The two tests now use `Harness.unheard`, which listens to nothing. Making `hold` itself deaf breaks tests that watch a statement make progress.

## 2027-01-01 back and forward
cmd-[ and cmd-] move through the tabs that were in front (WIN-16), recorded in one place around `app.update`. Closed tabs are passed over.
Full `blood test` on the Mac: 706 of 707; SQL-06 A9 timed out in the full run. The repo had moved, so `.local/ssh`, `.local/tls` and `.local/pgdata-tls` were
regenerated: the test scripts keep absolute paths in them.

## 2027-01-01 opening files from Finder and by drop
`vendor/patches/0003` lists opened and dropped paths in `open-request`; `Host.take_opened` reads it (WIN-17). Seen on the Mac with a re-identified copy of the
app: a .sql file opened at launch and another while running. Dragging onto a window and onto the Dock icon are not checked by hand.

## 2027-01-01 selectable text (WIN-18)
Errors, dialog SQL, plans and the dump command can be selected and copied; plurals and the quit button fixed. 709 tests and trace pass on the Mac.
`check.sh` stops on macOS at `native-test.sh` (it expects the Linux stall message); `poc/slice` and `poc/pqpoc` do not find `libpq-fe.h`.
Not tried in the real app.

## 2027-01-01 the highlight of selected SQL
In dialogs that show SQL a selection only turned the text white: its ground was the style of a text node, which paints none. `viewer.blood` now paints
it on the row, behind the text, which keeps its syntax colours. The WIN-18 test looks at what is painted, and fails on the old code.

## 2027-01-01 review of the whole codebase
Three reviewers read the whole tree (Claude: one maintainability and three code reviews; agy; codex), 64 findings, 60 after merging.
36 fixed (six of them in part): the COPY import now waits for libpq's buffer to empty before it hands over more (`shim.c`), an empty query is no error, the read-only
guard knows `reset`, quoted names and comments and covers startup SQL and Restore, a foreign key carries its target's relkind, a connection lost
mid-statement still says what was rolled back, Reconnect keeps manual commit, Find no longer cuts a character, a dialog with a tool or an import
running is not replaced, and `check.sh` no longer passes over a failed `pqpoc`. The rest are in the summary, `tmp/reviews/20270101-140139-code-review-summary.md`.
717 tests and trace pass on the Mac, but for `[SAFE-02] A9`, which fails now and then under load, before the changes too; `native-test.sh` fails there as before, and `shim-test.sh` (Linux only) was not run on the changed `shim.c`.

## 2027-01-01 rows for a foreign key, and a tidier query sidebar
Asked for after a look at BloodQL. Editing a foreign key lists the rows it may point at by name (EDIT-14), cmd-U previews the referenced row (DATA-19), queries and
folders are dragged in the sidebar and a double click renames (SQL-15), results can be closed (SQL-16). Completion finds names that need quotes. DDL no longer repeats
NOT NULL as constraints on Postgres 18, checked against a real one. Rebased on the review of the whole codebase. 726 tests and trace pass on the Mac; the picker,
the preview and the results bar were looked at in headless renders, dragging only in tests.

## 2027-01-01 a plainer README
The README said everything in body parts and the banner's line, "only reads what you actually open", could be read as saying nothing. The banner now says
"a POSTGRES CLIENT for macOS. stays fast with THOUSANDS OF TABLES. written in BLOOD." (`scripts/art.py`; the veins, the divider and the icon are unchanged). The README
states the problem (clients that read the whole catalog on connect), what Vein fetches and when, the timings, and the features under plain headings. The name, the art, the language
and the demo data keep the theme. The first line of `GUIDE.md` follows. No code changed. `check.sh` was not run to the end: `pg-test.sh` needs `apt-get`.
A review by codex found the README promising a question before every write on production: startup SQL runs without one, and a write inside a function is not seen. The README and `GUIDE.md` now say so.

## 2027-01-01 the referenced row in the record sidebar
The record sidebar has a switch over a table, Selected row or Referenced row (DATA-20), also in the … menu and the palette. The referenced row follows the
selected cell, one read at a time on the catalog's connection, and is only read. The choice comes back after a restart.

## 2027-01-01 security audit
A deepsec audit gave 28 findings; all are fixed. Operators another database user plants in a schema of the search path are no longer run (checked by running the suite with such operators in every database), a restart takes TLS and read-only settings from the saved connection, the tools check the root certificate, psql's key left its arguments, and row values left the log.

## 2027-01-01 reveal in sidebar
A table tab's menu and the palette have Reveal in sidebar (WIN-06). It shows the database list, opens the schema and puts the sidebar's cursor on the table, which is now
matched by name rather than oid. A partition has no row, so it is not offered once the tab has read its columns.
From review: an open list without the table or its oid is read again, even during a read. The palette leaves the command out for a schema the sidebar does not have.

## 2027-01-01 a faster check.sh
`blood test` ran the 729 tests one at a time: 142 s on a busy Mac with warm caches, before the other checks. The whole of `check.sh` now takes 126 to 140 s there (one early run of 1,277 s was the machine, not the script). Now the files run in groups at once
(`scripts/test-shards.sh`), beside the smaller checks, and every part runs even when one fails. `dbx_wait` slept its whole time while the host was looked up, 100 ms for
each connection a test opens; it now returns to the socket as soon as the lookup ends, in the app too. `theme.icon` copied the table of outlines at each index in debug builds.
Three tests that lost races under load (A9, R43, CAT-07) no longer depend on timing, and one waited 20 s for nothing. `native-test.sh` and two `poc` builds work on macOS.
`check.sh --quick` runs the tests of what is not committed yet, or the ones named, in 4 to 8 s. The script finds the PostgreSQL 16 of Homebrew by itself.

## 2027-01-01 CI
GitHub Actions run `scripts/check.sh` on Linux and macOS and build `Vein.app` (TESTING.md, CI). Changes now go through pull requests. Found on clean machines:
`pg-test.sh` needed `.local/` and a UTF-8 locale; `native-test.sh` did not serve the main queue on macOS; the `poc` shims did not look in Homebrew's keg for the libpq header.
Two tests failed under load and are fixed: `CAT-07` (answers taken in while sending, `Harness.late`) and `EDIT-04` R43 (the apply finished before the cancel).
Three more came up on the small macOS runner: F2 (the cancel went out after the statement had ended), `CONN-09` (the list of databases moved between press and release)
and the TLS tests (OpenSSL 1.1 made an invalid CA). The PERF budgets are tagged `perf` and run alone, in a release build:
in debug the runner needed 92 ms for a frame that takes 1 ms in release.

## 2027-01-01 status messages time out
A confirmation or a passing refusal leaves the status bar after 5 s (WIN-19). Errors, unknown outcomes, progress and connection states stay. Tests ran against the
Postgres and sshd of another worktree, so the TLS and SSH tests could not pass; `check.sh` was not run.

## 2027-01-02 releases from GitHub Actions
One run of `release.yml` takes a release from the version to the cask, with one approval before it is published (RELEASING.md). `scripts/release.sh` starts and follows it.
`homebrew.yml` became its last job, as a release published with the workflow token starts no other workflow. A first version in Blood that did the steps from the desk was dropped.
The environments, secrets, rulesets and `paustint/homebrew-tap` are set up. Not run yet: signing in CI, notarisation, publishing and the cask.
