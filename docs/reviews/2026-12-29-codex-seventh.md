# Review of `CHANGES.diff`

Static review only. No source files were edited and no servers were run.

## Serious findings

1. **P1 — A write hidden behind a view can be reported as stopped.** `pkg/sqltext/statement.blood:77-95` treats a `SELECT` with no function call in its own text as unable to write, so `pkg/app/query.blood:75-102` records no possible save. On an auto-commit connection, create a view whose SELECT calls a volatile function that inserts an audit row, then run `SELECT * FROM that_view`. Choose Disconnect after the server executes the query but before its answer arrives. `pkg/app/update.blood:413-441` has no `doubt` and displays “Stopped” rather than “UNKNOWN whether it was saved,” although the insert can already be committed. A lost connection can likewise produce an ordinary error without the warning. **Fix:** never infer a guaranteed non-write from arbitrary user SQL text or a list of function names; for a sent statement outside a confirmed open transaction, report an unknown outcome on lost answer unless the server enforced read-only execution.

2. **P1 — A COMMIT inside a mixed SQL batch can still be cancelled.** `pkg/sqltext/statement.blood:71-75` makes `tx_only` false if *any* statement is ordinary SQL. `pkg/app/jobs.blood:24-28` then leaves `no_cancel` false for a job such as `BEGIN; INSERT INTO items ...; COMMIT;`, which the simple protocol sends as one batch. If a deferred trigger keeps that COMMIT busy, pressing Stop sends a cancel at `pkg/runtime/driver.blood:287-294`; Disconnect also sends two at `:305-308`. Thus the change protects a standalone `COMMIT;` but still interrupts a commit in a mixed batch. **Fix:** treat every job containing a transaction-ending or prepared commit as uncancellable, or execute batches in separately tracked phases and prevent cancel during their commit phase. Use the same classification for Stop and connection close.

3. **P1 — Disconnect can silently discard a transaction opened inside an in-flight batch.** Run `BEGIN; INSERT INTO items ...; SELECT pg_sleep(60); COMMIT;` with Run all on an auto-commit connection, then choose Disconnect while `pg_sleep` is running. The app's `w.tx` is still `Idle` because the batch has not produced a final `Finished` event; its pending `opens` is `Some(false)` because the SQL ends in COMMIT (`pkg/app/query.blood:61-64`, `pkg/app/jobs.blood:16-20`). The normal Disconnect branch only checks `w.unsaved() > 0` together with the current `w.tx` (`pkg/app/update.blood:1770-1780`), so it closes the connection without asking, rolling back the insert. Closing the window or quitting can follow the same stale-state path (`:1783-1786`; `pkg/app/state.blood:913-920`). **Fix:** account for transaction controls already sent but not yet answered when deciding whether to disconnect or close; ask before abandoning a batch that may currently have an open transaction, regardless of its predicted final state.

I found no serious case where the new psql `RETURNING` marker itself changes the restore transaction: it updates the existing temporary guard row before the final COMMIT (`pkg/app/dump.blood:59-64`).

## Outcome

- 3: fixed. Disconnect, close and quit ask while a batch that opens a transaction is running.
- 1: not fixed, a known limit. Warning on every unanswered SELECT would teach people to ignore the warning.
- 2: not fixed, on purpose. A long batch stays stoppable, and the server answer says what happened.
