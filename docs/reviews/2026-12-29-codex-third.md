# Third correctness review

## Finding, ranked

### P1 — A failed `.sql` restore can still commit part of the file

**Location:** `review3/pkg/host/host.blood:711-714`, `review3/pkg/app/dump.blood:50-59`.

The deferred constraint guard protects the transaction that psql starts. A file can run `ROLLBACK` to discard that guard, start a new transaction, write data, and `COMMIT` it. If a later statement fails, Restore reports **Failed**, but the committed data remains. The UI does warn **PART OF THE FILE WAS SAVED**, so the outcome is disclosed, but the operation is not all or nothing. The throwaway real PostgreSQL test at `review3/pkg/testkit/review3_probe_tests.blood:57` restores `ROLLBACK; BEGIN; INSERT; COMMIT; SELECT 1/0;` and confirms that the inserted row persists.

**Fix:** Reject transaction control in a plain SQL file *before* running any of it, using a PostgreSQL aware lexer that ignores comments, quoted text, dollar quoted function bodies, and COPY data. In particular, reject `ROLLBACK`, `COMMIT`, `END`, and transaction chaining commands. Keep the guard as defense during execution. Add a regression that verifies both the failure and the database contents after `ROLLBACK` followed by a later commit.

## Checks that passed

- The 20 targeted V1–V15 regressions passed against PostgreSQL. They cover the `REVIEW2.md` fixes, including table and column drift before Apply, key reuse, explicit NULL inserts, restore failures, file bytes, drafts, clipboard, late reload, export failure, folder paths, selection, focus, and quoted EXPLAIN options. The inherited child row edit test also passed.
- `review3/pkg/testkit/review3_probe_tests.blood:4` uses the app to dump and restore a real schema. The plain dump exceeds 2 MB and contains 8,000 COPY rows, a dollar quoted function, an `hstore` extension, and `ALTER OWNER` statements for a separate role. Restore finished, and row count, function, extension, and ownership matched in the target database.
- `review3/pkg/testkit/review3_probe_tests.blood:75` opened an ordinary view and a materialized view and displayed their rows.

The broader `blood test -k ' V' --release` run passed 50 of 51 selected cases. Its one failure was an existing TLS fixture test that needs the separate TLS test server. The narrower V1–V15 run passed 20 of 20. All new probes passed in release mode. Tests used disposable databases and a disposable role on the local PostgreSQL test server.
