# Second review of the PostgreSQL client

**Recommendation: request changes.** The new selection and review code closes most paths from REVIEW.md. I confirmed fresh ways to affect the wrong row or column, a restore that reports failure after committing data, and loss of an open cell draft. Paths and line numbers below refer to `review2/`.

## P1 — wrong database changes or lost typed work

1. **Apply can run SQL against a different table or column from Review.** `pkg/app/update.blood:1052–1055,1618–1635`, `pkg/app/apply.blood:38–47`, `pkg/model/edits.blood:200–239`. Stage an x edit and open Review. From another connection rename x to old_x and y to x. Apply rebuilt the same text with the saved column name and wrote the former y, leaving old_x unchanged. Renaming shop.item to original and creating a new shop.item before applying a staged insert sent the insert to the new table. The preview comparison detects changes in staged state, but cannot detect catalog changes or that a relation name now resolves to another OID. Keep the loaded relation OID and column identity with the staged changes. Check them inside the transaction before the first write, and require a fresh page and Review if they differ. Probes `column swapped after review` and `retargeted relation`.

2. **A selected key can follow a different row after reload.** `pkg/app/table.blood:77–87`, `pkg/grid/state.blood:376–390,398–443`, `pkg/app/update.blood:875–879`. Select id 1. Another connection deletes id 1 and inserts a replacement with the same primary key. Reload preserves the selection because the row identifier is built from the key alone. Cmd-Backspace then staged and applied deletion of the replacement. PostgreSQL's xmin guard matched the newly loaded row, so it did not protect the original intent. Bind a selection to at least the loaded table OID, key and xmin, and clear it when any part changes. This leaves REVIEW.md findings 1 and 6 partially fixed. Probe `same key replacement`.

3. **An explicit NULL on a new row becomes a column default.** `pkg/app/table.blood:89–114,398–416`, `pkg/grid/update.blood:103–116`, `pkg/model/edits.blood:219–228`. Click Insert row on a table whose x defaults to fallback. Open the new x editor and click its NULL button. The new row displays NULL, but the action emits no edit because its initial representation is already `None`. Review shows DEFAULT VALUES and applying stores fallback. Record an explicit NULL separately from an omitted value for new rows. Probe `new NULL default`.

4. **A failed psql restore can commit its first half.** `pkg/app/dump.blood:65–71`, `pkg/host/host.blood:653–669`. Restore a file containing `BEGIN; INSERT; COMMIT;` followed by a blocked psql command such as `\echo`. The dialog reports failure and says the file holds a psql command, but the inserted row remains. `--single-transaction` cannot undo the script's own COMMIT. Refuse transaction control in the file before execution, or run the restore through an interface that keeps transaction control outside the file. Test failure cases against PostgreSQL for unchanged data. Probe `restore explicit transaction`.

5. **The restore wrapper deletes lines inside SQL data.** `pkg/host/host.blood:653–669`. If a dump starts with `\restrict Ab3`, the wrapper removes every exact matching `\restrict Ab3` line in the file. A matching line inside a multiline quoted value was silently removed. The restore reported success and saved `start\nend` in place of `start\n\restrict Ab3\nend`. The same line pattern can appear in COPY data. Parse only the actual pg_dump control commands without changing payload bytes, then feed unchanged data through the restricted psql session. Probe `restore drops data`.

6. **Opening a DDL dialog can discard a cell draft.** `pkg/app/update.blood:1419–1445,2029–2035`, `pkg/grid/update.blood:202–204`. Type a replacement in an inline table cell, then choose Add column from the command palette. The editor disappears and no cell change is staged. The DDL operation proceeds. `OpenDdl` is absent from the actions that preserve a draft. Commit or explicitly resolve the draft before any action changes focus away from that editor, including DDL and the other dialogs. Probe `ddl without draft`.

## P2 — data representation and file handling

7. **Equal external clipboard text is interpreted as the app's cached row.** `pkg/app/update.blood:832–855`, `pkg/app/table.blood:439–454`. Copy a row whose x is NULL. An external program can put the same TSV bytes on the clipboard. Paste uses the internal typed row solely because the text matches, preserving NULL. The external TSV path treats that empty field as an omitted column and uses x's default. The probe showed NULL for identical text and fallback after adding a trailing newline. Track clipboard ownership with a private format or a change token. Define one unambiguous NULL convention for external TSV. Probe `equal external clipboard`. REVIEW.md finding 8 is partially fixed.

8. **Refresh can replace text typed after the file check was requested.** `pkg/app/files.blood:36–51`, `pkg/host/host.blood:304–312`, `pkg/app/update.blood:1843–1846`. Open a saved query, change its file externally, request Refresh, then type more text before the read returns. The late `ScratchReloaded` installs a new editor without checking its revision. The new typing disappeared from the tab and went to a conflict file. Compare the requested editor revision on reply, preserve the live text and surface the conflict location. Probe `late reload replaces typed text`.

9. **Exporting an error result can erase an existing export.** `pkg/app/update.blood:1077–1108`, `pkg/app/table.blood:597–605`, `pkg/host/host.blood:495–502`. Run an invalid query, click Export, select an existing CSV, then confirm replacement. The app reports “Exported 0 rows” and replaces the old file with an empty file even though the result is an error. Disable export when the shown result has an error or no columns, and keep the destination until valid output is complete. Probe `blank export target replaces backup`.

10. **A directory can be reported as a successful dump destination.** `pkg/host/host.blood:693–704`. Choose an existing directory as the output file, confirm replacement and run pg_dump. The shell's `mv -f "$tmp" "$directory"` moves the partial file *inside* the directory and exits successfully. The dialog reports Finished, while the requested file path is still a directory. Reject directories and symlinks to directories before starting, and verify the final target type and name after rename. Probe `export directory target`.

## P3 — remaining interaction issues

11. **The Database scrollbar can disappear after switching from Queries.** `pkg/app/draw_side.blood:104–115,203–210,258–260`, `pkg/app/update.blood:1567–1571`. The sidebar still reuses a cached height from the taller Queries list. With enough schemas near the threshold, the Database bar vanishes until a wheel event updates the height. Invalidate and measure the active list on a mode switch. This is REVIEW.md finding 19.

12. **Escape from query results can leave no focused control.** `pkg/app/update.blood:815–816`, `pkg/app/draw_side.blood:180–194`. With Queries shown, Escape asks to focus the Database search field, which is absent. Focus an existing library control or the SQL editor. This is REVIEW.md finding 20.

13. **The column dropdown does not focus its Find field.** `pkg/app/draw_table.blood:32,92–95`, `pkg/app/update.blood:942–945`. Clicking the column button opens Find a column, but typing goes nowhere until the user clicks Find. Focus the field when opening and restore focus when closing. This is REVIEW.md finding 21.

14. **Cmd-click still replaces the row selection.** `pkg/grid/draw.blood:293–301`, `pkg/grid/update.blood:427–450`. The pointer event forwards Shift and discards Cmd. The toggle behavior described in `docs/spec/DESIGN.md:56` is unavailable. Forward Cmd and keep an explicit set of selected row identities. Selection colors for inserted or deleted rows also remain overridden by their row marks in `pkg/grid/draw.blood:57–66`. This is REVIEW.md finding 22.

## Status of REVIEW.md

| Earlier findings | Status in this revision |
| --- | --- |
| 2, 3, 4, 5, 7, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 | **Fully fixed for the scenarios reported.** The corresponding U tests, the scroll test and targeted reruns passed. |
| 1, 6 | **Partially fixed.** Stable keys prevent positional retargeting, but reusing a key after reload still retargets deletion. See finding 2. |
| 8 | **Partially fixed.** Empty clipboard paste is rejected. Equal external text can still select the internal cache. See finding 7. |
| 19, 20, 21, 22 | **Open.** The sidebar height, Escape focus, dropdown focus and Cmd-click paths remain as described above. |

The new Review viewer shows every staged statement, provides scrolling and preserves the Apply action. The earlier hidden non-UTF-8 copy, block Backspace, bulk NULL undo, reordered column selection, typed query NULL, delayed cancel, horizontal wheel hang and toolbar undo probes no longer reproduced. The session identity check now runs on the writing connection.

## Verification

I ran 123 existing tests across the new review suites, runtime, grid and UI. All functional tests passed. One grid performance test exceeded its 4 ms threshold in the debug build and passed when rerun in release. Twenty new follow-up probes passed against throwaway PostgreSQL databases. They assert the behaviors above, including writes verified by an independent connection. One export streaming probe was inconclusive and is excluded from the findings.

The probes are stored in `review2/probes/` as text to keep normal test runs unchanged. Copy `verify_again_tests.blood.txt` to `pkg/testkit/verify_again_tests.blood` in `review2/` and run `blood test -k 'ZV '` against the local disposable test server on port 54329. The probes create and drop only `dbx_zv_*` databases.
