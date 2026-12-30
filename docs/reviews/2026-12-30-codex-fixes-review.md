# Review 14

Static review of the supplied changes. Paths are relative to `review14/pkg/`. Findings are ordered by impact.

## 1. Manual commit can let an executing EXPLAIN commit immediately

`app/query.blood:29–36,58–76,159–166`, `sqltext/statement.blood:248–255`

With manual commit enabled and the session idle, run `EXPLAIN ("analyze" true) UPDATE items SET qty = 0 WHERE id = 7` and accept any write confirmation. The tokenizer preserves the quotes. The new detector misses the quoted option, reaches UPDATE and classifies the statement as plan-only, skipping BEGIN. PostgreSQL accepts the [quoted option name](https://github.com/postgres/postgres/blob/REL_17_STABLE/src/backend/parser/gram.y#L11142-L11152) and [executes the update](https://www.postgresql.org/docs/17/sql-explain.html), leaving nothing to roll back.

**Fix.** Share the SQL classifier that already recognizes quoted options. Only exempt statements proven to be plan-only and keep manual transaction protection for uncertain syntax.

## 2. Stop again can cancel an unrelated queued write

`runtime/driver.blood:425–447`, `app/draw.blood:236–240`, `app/update.blood:1341–1345,3060–3063`, `app/query.blood:183–205`

Stop a long query in A. If cancellation fails and the window shows the retry banner, switch to B with a write queued behind A. Click the banner's **Stop again**. The failure carries no job ID and the button dispatches the ordinary foreground Cancel action. It drops B's write while A continues without a retry.

**Fix.** Include the running job ID in the failure event and banner. Use a dedicated retry action that checks the same job is still running and targets it alone.

## 3. Stopping one queued query also stops an earlier export from its tab

`app/update.blood:1858–1868`, `app/query.blood:188–201,248–252`, `app/draw_table.blood:377`, `runtime/driver.blood:296–305`

Export all rows of a truncated, rerunnable query. While the export runs, submit another query in that tab and click its **Stop** button while it says Queued. The export has its own job and leaves `query.running` false, so the second submission is allowed. The foreground lookup collects both job IDs. The driver removes the waiting query and cancels the running export.

**Fix.** Bind the query toolbar's Stop action to `query.job` and its associated automatic BEGIN. Give exports a separate cancellation target.

## 4. The catalog-loss probe changes an open transaction

`app/update.blood:1202,1327–1333`, `app/jobs.blood:46–49`

Run BEGIN, then let only the catalog connection fail during a metadata lookup. With no session job pending, recovery sends a hidden `SELECT pg_catalog.current_setting(...)` on the user's session. This becomes the transaction's first query. A subsequent `SET TRANSACTION ISOLATION LEVEL SERIALIZABLE` from the default read-committed level now fails. In repeatable read the probe can also establish the snapshot earlier than intended. See [PostgreSQL transaction rules](https://www.postgresql.org/docs/17/sql-set-transaction.html).

**Fix.** Require an idle transaction state as well as an empty session queue before probing with SQL. Rely on the socket watcher while a transaction is open.

## 5. Partial password deletion can still remove the Keychain entry

`app/update.blood:2333–2337`, `app/conns.blood:119–123,142–150`, `model/profiles.blood:89–93`

Load a saved profile with a multi-character password and no other profile sharing its account. Press Backspace once, change the database name and save. The ambiguous edit sets `password_lost` and suppresses the explicit clear. Changing the database also changes the account key. With no replacement password, the old-account cleanup calls `drop_password` and deletes the only stored copy.

**Fix.** When the password edit is ambiguous and the account changes, pause the save before replacing the profile. Require re-entry or an explicit decision about the old credential before deleting it.

## 6. Undo skips the conflict resolution and removes the original edit

`app/conflict.blood:71–77`, `model/edits.blood:70–78,115–132`

Stage one cell edit, encounter a concurrent update during Apply, choose Keep Mine and undo once. Keep Mine saves a snapshot and changes only the target row's `xmin`. The redo eligibility check considers that version, but undo's snapshot comparison ignores it. Undo skips the pre-resolution snapshot and restores the state before typing, losing the staged edit.

**Fix.** Include `xmin` in the shared snapshot comparison used by undo and redo. Verify that the first undo restores the prior version with the edit intact and the second removes the edit.

## Outcome

All six were real and are fixed. Tests F1 to F6 are in `testkit/review16_tests.blood`; each fails when its fix is taken out.

1. The tokenizer's words decide in one place (`sqltext.only_plans`): an EXPLAIN is a plan only when every option is one known to run nothing and what follows is a statement it takes. A quoted option, an unknown one or `analyze off` keeps the BEGIN. The confirmations and the read-only check use the same answer.
2. The driver names the job that goes on, the banner keeps it, and Stop again stops that job alone. If it has ended meanwhile, nothing is sent.
3. Stop in a query tab is about its statement and that statement's own BEGIN. An export from the tab is stopped by cmd-. once no statement of the tab runs or waits.
4. The session is only asked when no transaction is open. The question itself is now `SHOW transaction_read_only`, which takes no snapshot: the same query also ran after `BEGIN READ ONLY`, where it did the same harm.
5. When the hidden password was partly deleted and the account changes, the first Save is refused and says why. Saving again saves without a password and leaves the old one in the keychain. A saved password is deleted along with its account only if it was shown in the form and then taken out as a whole; before, one that the keychain had refused to show went too.
6. The version a change is meant for is part of what undo compares.
