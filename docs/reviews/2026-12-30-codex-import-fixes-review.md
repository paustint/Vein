# Review 16

Static review of the supplied snapshot. Paths are relative to `review16/pkg/`.

## 1. COPY can accept a new server while the grid still shows the old one

`app/update.blood:420–437,632–643,836–837,3021–3028`, `app/table.blood:71–75,344–352`, `app/copy_in.blood:35–38,68,106–111`

**Trigger.** Reconnect through the same endpoint after it switches to another cluster with matching table OIDs and columns. Let the identity query succeed but the page refresh fail, for example because of a statement timeout. The old page remains editable. Preview captures the new window identity even though the displayed rows still carry the previous `loaded_on`. Both the local comparison and the SQL guard accept the new destination. There is also a window before identity arrives when both identity strings are empty and the SQL identity check is omitted.

**Fix.** Require a successful page load on the current connection before preview and submission. Bind the plan to that page's server and connection generation. Reject empty or mismatched identities and invalidate the preview on reconnect.

## 2. A delayed cancel can discard work from before the import

`pq/shim.c:214–218,243–250`, `runtime/driver.blood:388–406,549,617–624,676–680`, `pq/pq.blood:185–188`

**Trigger.** With earlier uncommitted edits, stop a streaming COPY on a build using the older blocking cancel API. Let the separate cancellation connection stall for over 30 seconds while the main connection delivers CopyFail and receives the error. The transaction is now in the failed state, recoverable by rolling back to the import savepoint. The timeout protects only `.InTransaction`. It calls `finish(last: true)`, bypasses savepoint recovery and closes the session, losing all earlier edits.

**Fix.** Protect a failed transaction with a pending savepoint rollback as well. Retain the result until cancellation settles, then execute the rollback and release. Require explicit confirmation before abandoning the session.

## 3. A changed numeric scale can silently round imported data

`app/copy_in.blood:55–63,69`, `model/catalog.blood:64,168–171`

**Trigger.** Load the table before starting a repeatable-read transaction, then preview a file for a `numeric(10,2)` column. Before COPY locks the table, another connection changes the column to `numeric(10,0)`. Its name, number and table OID still match. Both guards skip the type and modifier comparison at this isolation level, so PostgreSQL can [round the incoming value](https://www.postgresql.org/docs/17/datatype-numeric.html) from `12.75` to `13`. Serializable transactions have the same gap.

**Fix.** Verify current mapped types and modifiers under the target lock using live relation metadata. If that cannot be done reliably with the transaction's snapshot, refuse direct import and explain how to obtain a fresh preview.

## 4. File verification can reject an import after opening a manual transaction

`app/copy_in.blood:118–121`, `app/query.blood:148–157`, `runtime/driver.blood:239–246`, `runtime/import.blood:59–73`

**Trigger.** Start idle in manual-commit mode, preview a CSV, replace it and press Import. The automatic BEGIN runs first. The reader rejects the changed file before the COPY job creates a savepoint, reports the refusal and continues. The session stays idle in a transaction even though no import SQL ran. A later statement can inherit that transaction.

**Fix.** Open and verify the reader before issuing an import-owned BEGIN, or track whether this import actually opened the transaction and roll it back on preflight failure. Preserve any existing user transaction.

## 5. CRLF charges an extra byte to the following record

`sqltext/csv_copy.blood:75–85,136–157`

**Trigger.** After a CRLF header, supply a row of 63,999,999 unquoted ASCII bytes followed by CRLF. The header's CR resets the counter. Its LF increments the next record's count before being skipped. The next CR then trips the 64,000,000-byte limit. The identical row with LF line endings passes. Put smaller rows before the large row so the preview has complete data records.

**Fix.** Skip the LF belonging to a preceding record's CR before incrementing the counter. Count field content consistently across LF, CRLF and EOF, including when the two terminator bytes span chunks.

## Outcome

All five were real and are fixed. Tests F1 to F5 are in `testkit/review18_tests.blood`, `runtime/driver_tests.blood` and `sqltext/csv_copy_tests.blood`; each fails when its fix is taken out.

1. A window counts its connections, and a table's tab keeps which one its rows and its columns were read on. A file goes straight in only while both are the connection the window has now and the page came from the server it reaches; the preview keeps the same two and is dropped with the connection. A server that will not say which one it is counts as itself for one connection only. Editing in Structure follows the same rule.
2. A failed transaction whose savepoint is still there is kept like an open one: the answer waits until the cancel has settled, and only then is the savepoint gone back to. Until then the window says that the cancel is still on its way, and giving up the connection stays the user's decision.
3. An old snapshot shows the old types, so there the check makes a temporary table `LIKE` the target, which takes its columns as they are now, compares types and modifiers with it and undoes it at once. Where that is not allowed, the import is refused with the reason and what to do.
4. The import opens the transaction of manual commit itself, after the file was looked at. If it fails for any reason, a transaction it opened is closed again; one that was open before stays.
5. Only what is in the record counts towards its length, not what ends it, whichever way that is written and wherever the pieces of the file are cut.
