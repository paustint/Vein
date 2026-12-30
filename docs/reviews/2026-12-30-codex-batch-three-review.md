# Review 15

Static review of the supplied snapshot. Paths are relative to `review15/pkg/`. Findings are ordered by impact.

## 1. A stopped COPY can resume and commit after cancellation fails

`runtime/driver.blood:321–338,443–465,525–548`, `app/import.blood:302–306`

**Trigger.** Start a direct import in autocommit while another transaction holds a conflicting table lock. Press Stop before the server requests data. If the cancellation request fails or times out, `check_cancel` clears `l.stopping`. Once the lock is released, `feed_copy` sees no stop request and sends the entire file followed by a successful end. The dialog can still say “Stopping…” while the rows are being sent.

**Fix.** Latch cancellation on the import job in every phase. Keep it separate from the cancellation transport's retry state. Once latched, send only a failing COPY end when the server requests input, retrying that end under backpressure.

## 2. A replacement table can receive an import previewed for the original

`app/copy_in.blood:22–44,48–66`, `app/import.blood:151–170`, `app/apply.blood:84–121`

**Trigger.** Preview a direct import, then have a migration rename the target and create a new table under its old name with compatible columns. Import still validates against cached metadata and sends COPY by name. The replacement receives the rows. The page reload happens after the write and cannot protect an autocommitted import.

**Fix.** Capture the server, relation OID and mapped column identities at preview. On the writing connection, lock and verify the target inside the same transaction as COPY. Roll back on mismatch and require a new preview. Preserve the user's outer transaction with a savepoint.

## 3. Replacing the source file can silently mix records or swap mapped columns

`runtime/import.blood:29–49`, `sqltext/csv_copy.blood:125–139`, `app/copy_in.blood:25–41`

**Trigger.** Replace a previewed CSV with an equal-length file whose modification time was preserved, as can happen when restoring files. If the header changes from `first,last` to `last,first`, the stream checks only its width and skips it. The old positional mapping silently swaps values. Because each 64 KiB read reopens the path, replacement during import can also splice two versions into one successful COPY.

**Fix.** Retain one file descriptor throughout streaming, compare file identity with the preview and verify the decoded header against the preview before sending rows. Check for changes again before sending a successful end.

## 4. Tunnel loss can hide an uncertain COPY commit

`host/host.blood:643–648,952–955`, `app/update.blood:486–492,511–527,1416,2445–2453`, `runtime/driver.blood:636–645`

**Trigger.** Lose the SSH tunnel after an autocommit COPY sends its successful end but before its result arrives. If the tunnel status is observed first, the host delivers TunnelLost ahead of the database result. Disconnect removes pending jobs, and the list of writes checked for an unknown outcome omits `CopyIn`. A later result has no pending job to match. The user gets no warning that retrying could duplicate committed rows.

**Fix.** Include the active COPY in disconnect outcome handling. Preserve the driver's indication of whether a successful end could have reached the server. When uncertain, warn the user to verify the target before retrying.

## 5. Choosing NULL in the single-cell picker can clear an entire selection

`app/palette.blood:85`, `app/update.blood:1186–1194,1142–1147`, `app/values.blood:143–152,179–185`

**Trigger.** Select a rectangle of nullable cells with the cursor on a boolean or enum. Use the command palette's **Set cell to** picker and choose NULL. This path preserves the rectangle. Ordinary choices target one cell, but NULL dispatches the bulk row-menu action and stages NULL across every editable cell in the rectangle, including unrelated columns.

**Fix.** Route the picker's NULL through a single-cell action carrying the same tab, page, row and column as other choices. Keep bulk NULL separate.

## 6. Stop waiting on one table can roll back another tab's Apply

`app/draw_table.blood:139–144`, `app/update.blood:663–686,2136–2141`, `app/locks.blood:56–79`

**Trigger.** Leave table A waiting on a metadata lock. Start a slow Apply on B, switch back to A and click **Stop waiting** on A's table notice. The button dispatches generic Cancel. While Apply is active, Cancel bypasses `stop_waiting`, marks B's batch cancelled and sends a session-wide cancel. A keeps waiting.

**Fix.** Give the table notice a dedicated action keyed by tab and wait generation. Clear only that metadata wait, even during Apply. If the wait has ended, do nothing.

## 7. A long CSV record can freeze the window and prevent Stop

`runtime/import.blood:21–24,53–70`, `runtime/driver.blood:535–557`, `sqltext/csv_copy.blood:83–90,113–123`

**Trigger.** Put an unterminated quoted field after valid preview rows in a large file. Each read adds to the same record without producing output. The empty-output branch immediately reads again, bypassing the 8 ms time check until EOF. The UI cannot process Stop during that loop, and the parser can retain nearly the entire file in memory.

**Fix.** Check the time budget after every input chunk, including those producing no output. Bound record size with a clear line-specific failure or spool oversized records, and abort COPY on failure.

## Outcome

All seven were real and are fixed. Tests D1 to D7 are in `testkit/review17_tests.blood` and `sqltext/csv_copy_tests.blood`; each fails when its fix is taken out.

1. The job itself remembers that Stop was asked for, whatever becomes of the request to cancel. Once it was, the only end the server is ever told is a failed one.
2. The preview keeps the server, the table's oid and the number, name and type of its columns. The COPY goes in one message with a check before and after it, so all of it is one transaction, or one savepoint in an open transaction. The first check holds the table; the second sees which table the rows really went to, and undoes them if it was another. After a refusal the table is read again and the file has to be previewed again. Types are not compared in a REPEATABLE READ or SERIALIZABLE transaction, where the catalog may be old; names and numbers are.
3. The file stays open from the first byte to the last. Device, inode, length and both times, also the one that a copy does not preserve, have to be those of the preview, and are looked at before each piece and before the end is sent. The header has to say what it said in the preview.
4. The driver says when it has sent the end, and how many rows that was. If the connection or the tunnel goes after that, the outcome is UNKNOWN; before it, nothing was imported, and that is said. What the database sent is now taken in before a lost tunnel is.
5. NULL in the list of values is an action of its own, for that one cell.
6. Stop waiting names its tab and its wait, and touches nothing else.
7. The time is looked at after every piece. A record over 64 MB is refused with the line it begins on.

Looking over the import once more turned up these, fixed with tests E1 and E2:

- Rows that a trigger leaves out were not mentioned: the message now says how many the file had.
- As with staged rows, it is said when a column fed by a sequence was given values of its own.
- A `statement_timeout`, or a cancel by somebody else, was reported as "Stopped", as if the user had asked.
- A session ended by an administrator before all of the file was sent could be reported as UNKNOWN.
