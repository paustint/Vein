# Review 11

Static review of the guarded DDL changes. Paths are relative to `pkg/`.

### 1. Critical — Drop Column can delete a replacement column

`app/ddl.blood:233–240, 318–323`, `app/ddl_guard.blood:75–78, 86–91`

Open Drop Column on a populated table. Before confirmation, another window renames that column and gives a different populated column its old name. Both OID checks pass because the table is unchanged. The command drops the second column. Rename, type, default and nullability changes have the same problem.

Capture the selected column’s `attnum`, already read at `model/catalog.blood:56,118`. Under the table lock, verify the table OID, attribute number, name and [live attribute status](https://www.postgresql.org/docs/current/catalog-pg-attribute.html) before acting. Use a current catalog view or refuse stale transaction snapshots.

### 2. Critical — Drop Table can destroy partitions absent from the preview

`app/ddl.blood:259–262, 305–309, 506–518`, `app/ddl_guard.blood:75–86`

Open Drop on a partitioned parent. After the list loads, another session attaches a populated partition. Drop still takes the parent-only lock and skips the descendant comparison, which runs exclusively for Truncate. The parent OID matches. PostgreSQL gives partitions an [automatic dependency](https://github.com/postgres/postgres/blob/REL_17_STABLE/src/backend/commands/tablecmds.c#L348-L349), so the newly attached table [also disappears with CASCADE off](https://www.postgresql.org/docs/17/catalog-pg-depend.html). Drop can even proceed while the list is pending or after it failed.

Require a successful preview for partitioned drops. Lock the tree and compare its current OIDs against the preview before dropping, including when the preview was empty. Refuse snapshots that cannot see intervening attachments.

### 3. High — Rename can succeed on a replacement in the original schema

`app/ddl_guard.blood:49–56`, `app/ddl.blood:379–387`

Request a rename from `shop.item` to `archive`. After the preliminary check, a second session moves the original to `history.archive` and creates another `shop.item`. The block renames the replacement to `shop.archive`. Its final check passes because the original OID now has the bare name `archive` in another schema. The rename branch never uses the source identity predicate. A routine moved to another schema has the same problem.

Lock and verify the source before rename. Then resolve the fully qualified destination, including routine argument types, and require that it maps to the picked OID. Reject the operation if that identity cannot be held stable.

### 4. High — A prefilled schema can silently lose its guard

`app/ddl.blood:229–232, 246–249, 305, 342–361`

Keep a table tab open while another window renames its schema. Refresh the schema list, then open Drop Schema from the palette on the stale tab. The old name is filled in, but no sidebar entry matches it. The dialog leaves both the OID empty and `unknown` false. If the old name is reused for an empty schema before execution, the app drops that replacement without either check. A populated replacement is also at risk if CASCADE was selected.

Carry the schema OID with the tab or resolve it from the original relation OID. Mark unresolved prefilled targets unknown and refuse execution. Keep deliberate name entry separate from prefill.

### 5. High — Refresh can replace the contents of a different materialized view

`app/ddl_guard.blood:28–32`, `app/ddl.blood:101–102, 210, 356–363, 417–420`

After the lookup succeeds, another session renames the view and puts a different materialized view at the same name. Refresh receives plain name-based SQL. [Refresh replaces the stored contents](https://www.postgresql.org/docs/current/sql-refreshmaterializedview.html) of the replacement. The maintenance classification also suppresses the commit reminder when the refresh is still pending in a manual transaction.

Treat refresh as a data change. Hold and verify the selected view through execution, preserving the requested concurrency semantics, or disable modes without an identity guarantee. Show the pending-commit status when the transaction remains open.

### 6. High — A guard refusal can cost earlier work in an open transaction

`app/ddl_guard.blood:47–49, 78–84`, `app/ddl.blood:356–363, 394–411`, `runtime/driver.blood:218–232`

With unsaved edits in a READ COMMITTED transaction, let a table be replaced after the preliminary lookup. The block locks the replacement and raises the “Nothing was done” exception. The driver only wraps data reads or read-only jobs in its recovery logic. This DDL is a user job without a savepoint. [PostgreSQL aborts the surrounding transaction](https://www.postgresql.org/docs/current/tutorial-transactions.html), leaving earlier work uncommittable unless a suitable savepoint already exists. A whole-tree truncate in REPEATABLE READ reaches the same failure deliberately.

Check unsupported isolation levels before raising an error. In an existing healthy transaction, establish a private savepoint before the guard, release it on success, and roll back to it and release it on failure or cancellation. Wait for recovery before reporting the outcome and disclose any failure to preserve the transaction.

## Outcome

All six were real and are fixed, with tests G1..G6 in `testkit/review13_tests.blood` and one in `runtime/driver_tests.blood`. Each finding's fix was taken out to see a test fail; for the rename that was the look at the schema afterwards, not the lock before it. Where the check before the statement and the one inside it cover the same case (the isolation level), both had to go.

1. The dialog keeps the numbers of the columns on screen. Under the table lock the block requires that number to have that name still, and not to be dropped. A typed column that the open table does not show is refused: refresh first.
2. Dropping a partitioned table needs its list, from the menu and from the palette. While it is being read, or when that failed, nothing is sent. The block locks the whole tree and compares it with the list, an empty one too. A partitioned table is not dropped by a typed name, which has no list.
3. Before a rename the block checks the source: tables are locked, views held, schemas and routines looked at. Afterwards the picked oid must have the new name in the schema it was in. A name is unique there (for a routine with its argument types), so that settles it. No hold is taken on a schema or routine, since that would leave a trace after a rename. Holding a view gives it to the owner it has; if its catalog row changed meanwhile, nothing is done.
4. A filled-in schema that is not listed is refused. One that is listed must also be the schema the open table is in, by oid. A typed name is taken as meant.
5. A refresh goes in the block as well: look, refresh, look again, or undo it all. The refresh holds the view itself, so CONCURRENTLY still lets others read. It counts as a change, and in an open transaction the status says to commit.
6. In an open transaction every statement of these dialogs runs under a savepoint of the driver's own. It is undone after an error or a Stop, before anything is reported; if that fails, the message says the transaction has to be rolled back. The looks beforehand run the same way. Tested in manual commit with an earlier insert: a refusal after waiting for a lock, a Stop, a server error and a success, then a commit that keeps the insert. REPEATABLE READ and SERIALIZABLE are refused before anything is sent (a refresh is not, as it reads nothing old).

Left as it is: vacuum, analyze and reindex have only the look beforehand. Indexes, and names typed into the palette's dialogs, go by name.
