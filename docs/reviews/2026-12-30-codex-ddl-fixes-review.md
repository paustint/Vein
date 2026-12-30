# Review 18

Static review of the supplied snapshot. Paths are relative to `review18/pkg/`. Findings are ordered by impact.

## 1. TRUNCATE CASCADE can empty unlisted partitions

`app/ddl_guard.blood:68–78,243–245`, `app/ddl.blood:196–202,469`

**Trigger.** Give just one partition B1 of B a local foreign key to ordinary table A. Have a partitioned table C reference B through a foreign key declared on C. Truncate A with CASCADE. The preview follows A → B1 → C. The constraints for C's leaves point to B, so the query misses those leaves. [PostgreSQL's foreign-key traversal](https://github.com/postgres/postgres/blob/REL_17_STABLE/src/backend/catalog/heap.c#L3637-L3755) climbs through `conparentid` and scans again for references to B. It [empties C's partitions too](https://www.postgresql.org/docs/17/sql-truncate.html). Repeating the incomplete query after execution accepts the same list, even if a populated leaf was attached to C after confirmation.

**Fix.** Follow parent constraints to their roots and include the resulting referencing relations recursively. Keep referenced ancestors used for discovery separate from the tables actually emptied. Use that closure for preview, staged edits and verification under lock.

## 2. Failed server identification silently disables the database check

`app/update.blood:933–942,1265`, `app/ddl.blood:409–413,456–457`, `app/ddl_guard.blood:192–193`

**Trigger.** Use a role denied access to `pg_control_system()` behind a pool that can route successive transactions to different databases. The identity failure produces a local `?job` marker. A table read from one database and a drop executed on another can pass when the qualified name and OID coincide, for example after copying a database. The marker stays the same within the window and the block omits the server comparison entirely.

**Fix.** Obtain a verifiable server and database identity with the reading role and compare it inside the executing transaction. If unavailable, require a pinned connection shared by the read and change or refuse the change with an explanation.

## 3. Palette Drop index and Rename index can act on a replacement

`app/ddl_guard.blood:31–36`, `app/ddl.blood:145,519–520,551,572–576`

**Trigger.** Enter an index name in the palette. Between the successful lookup and execution, have another session rename that index and create a same-named index on a different table in the schema. The lookup records the original OID in `met`, but only fixed Drop index uses it. Both palette actions send plain SQL and can change the replacement.

**Fix.** Require identity for both operations. Reuse the guarded drop and add Rename index to the relation rename checks, including the original OID, destination schema and new name.

## 4. Editing a prefilled default can still rebind a built-in function

`model/catalog.blood:64,78–80`, `app/ddl.blood:270,380–381,458`, `app/ddl_guard.blood:239`

**Trigger.** Start with a text default using `pg_catalog.lower(text)`. Set the writer's path to `tenant, pg_catalog` where `tenant.lower(text)` exists. The empty catalog path still leaves built-ins visible, so the editor shows an unqualified `lower`. Change only the string argument and submit. The unchanged-value check no longer applies and [the writer resolves the tenant function first](https://www.postgresql.org/docs/17/ddl-schemas.html#DDL-SCHEMAS-CATALOG). Future inserts use a different function.

**Fix.** Give edits of deparsed expressions a consistent resolution context. Put `pg_catalog` first for the execution of these edits, restore the previous path afterward, and require explicit qualification for intentional overrides.

## 5. Creating an index can time out on an unrelated inheritance child

`app/ddl_guard.blood:206–208`

**Trigger.** Keep an insert open on a child created with ordinary `INHERITS`. With a short `lock_timeout`, create an index on the idle parent. The guard's [recursive SHARE lock](https://www.postgresql.org/docs/17/sql-lock.html) conflicts with the child's writer. [PostgreSQL's CREATE INDEX](https://github.com/postgres/postgres/blob/REL_17_STABLE/src/backend/tcop/utility.c#L1398-L1416) would only build and lock the parent in this case.

**Fix.** Use `LOCK TABLE ONLY` for kind `r` and retain recursive locking for partitioned parents of kind `p`.

## Outcome

All five were real and are fixed. Tests T1 to T5 are in `testkit/review20_tests.blood`; the fixes were taken out one by one and the tests failed.

1. **TRUNCATE CASCADE and partitions.** The list follows a key up through `conparentid` to the partitioned table it belongs to, and takes in whatever else refers to that one, as
   PostgreSQL does. Tables only looked at on the way up are not listed, since they are not emptied. One query serves the dialog, the staged edits and the check after the
   TRUNCATE, so a partition attached since stops it (T1).
2. **A server that does not say which it is.** A role denied `pg_control_system()` is told apart by the microsecond the server was started in and the oid of the database, which
   any role may read. Changes from the menus, Structure and the palette, applying staged edits and COPY imports all compare it in their own transaction. Ordinary changes work
   as before. Only where `pg_postmaster_start_time()` is denied as well are guarded changes and COPY imports refused, with the reason (T2). Found beside it: Rename and Drop
   schema opened from the palette did not compare the server at all; now they do, as does whatever is opened before the server has answered.
3. **The palette's Drop index and Rename index** are held to the oid that was found, and a rename is checked after as a table's is (T3).
4. **An edited default or type.** What was filled in and then edited runs with `pg_catalog` first in the search path, which is put back right after, also in an open transaction.
   Another function of a built-in's name needs its schema written; the dialog for a default says so. Text typed from nothing goes by the session's path, as before (T4).
5. **An index on a parent** locks that table only; one on a partitioned table still takes its partitions, which get the index too (T5).

Left as it is:

- The server is asked who it is on the session, once for each connection. A pool that sends successive transactions to different databases may have answered that from one and
  the lists from another; only the statement's own transaction is compared. Each read would have to carry the answer to close this.
- With the start time as the only mark, a restart behind a pooler that keeps the connection makes changes ask for a new connection, and staged edits from before cannot be applied.
- Where the server says nothing at all, staged edits are still applied within one connection, checked by the table's oid and the rows' values.
