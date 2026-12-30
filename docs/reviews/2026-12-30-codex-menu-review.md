# Review 10

Static review only. Paths are relative to `pkg/`. Findings are ordered by impact.

### 1. Critical — A replacement can be dropped or truncated after the OID check

`app/ddl.blood:289–309, 323–331`

The lookup returns to the UI before the app sends the name-based statement. Another window can rename the original and put a different table at the old name between those operations. The old OID passes and the statement acts on the replacement. Even manual mode can start its transaction after the check.

For relations, acquire the appropriate lock first, recheck the qualified name and OID under that lock, and retain it through execution in the same transaction. Roll back on mismatch. For other object kinds, require an equivalent server-side identity guarantee or disable the unsafe action. A transaction around the lookup alone leaves the race open.

### 2. Critical — An unresolved table menu skips identity checking entirely

`app/session.blood:133–134`, `app/update.blood:158–165, 936`, `app/context.blood:180, 205–206`, `app/ddl.blood:289–299`

Open the palette’s Table menu while a restored tab is resolving, or after resolution failed because the table disappeared. The menu captures an empty OID. If another window creates a table at that name, confirming Drop or Truncate sends SQL directly. Even a successful resolution after opening the menu leaves the captured OID empty.

Disable object-specific writes until resolution succeeds. Reject fixed dialogs with an empty OID at execution and require reopening the menu on the resolved object.

### 3. High — Truncate can empty separate child tables with CASCADE unchecked

`app/ddl.blood:121, 194, 408`, `app/context.blood:178, 205`

Choose Truncate on an ordinary inheritance parent. The dialog describes one table and offers an opt-in for referencing tables. The generated statement also empties all inheritance descendants, including children in other schemas. [PostgreSQL documents descendant expansion independently of CASCADE](https://www.postgresql.org/docs/current/sql-truncate.html).

Default to `TRUNCATE ONLY` for ordinary tables. Identify inheritance and partition trees, disclose the affected descendants and require explicit agreement before truncating the tree.

### 4. High — Stop during Checking can still allow the destructive statement to start

`app/ddl.blood:316–331, 442–443`, `app/update.blood:529–546, 2537–2539`, `runtime/driver.blood:263–276`

Press Stop after the driver finishes the lookup but before the UI processes its reply. The session cancel can find an idle connection. The dialog still considers the check live, so its successful reply dispatches the destructive SQL. Closing the dialog already prevents this.

Invalidate the checking job synchronously on Stop and ignore its late result. Reserve driver cancellation for work still in flight.

### 5. High — Running an unchanged view definition can redirect its dependencies

`app/jobs.blood:58–60`, `app/update.blood:798–807`, `model/catalog.blood:174, 188–193`

Open a view over `public.orders` when the metadata connection sees that table first. The [PostgreSQL deparser](https://doxygen.postgresql.org/ruleutils_8c_source.html#l13981) can emit bare `orders`. If the editor session has `tenant, public` as its [search path](https://www.postgresql.org/docs/current/ddl-schemas.html#DDL-SCHEMAS-PATH) and a compatible `tenant.orders`, explicitly running the generated `CREATE OR REPLACE VIEW` silently redirects the original view to tenant data.

Deparse under a controlled, restrictive metadata search path that forces qualification of application objects. Test round trips with two schemas containing identically named tables.

### 6. Medium — Return can stage a different row command after metadata arrives

`app/update.blood:637–638, 758–760`, `app/context.blood:317–329, 437–459, 497–518`

The page can arrive before foreign-key metadata on the other connection. Highlight Set to NULL on a nullable foreign-key cell. When the metadata arrives, the menu inserts Follow above the editing commands. The stored highlight is a numeric index, so Return now stages Duplicate row. The page ID stays the same.

Track the highlighted command by stable entry ID and revalidate it at activation. Clear the highlight or close the menu if that command disappears.

### 7. Medium — Read-only users still see destructive commands

`app/palette.blood:73–81, 96, 196–204`, `app/update.blood:746–750`, `app/context.blood:85, 180, 303`

On a read-only profile the palette still offers Delete rows and the Drop operations outside the write guard. The DDL execution guard refuses them later. Separately, connect with a writable profile to a session reporting `default_transaction_read_only=on`. The app reads that setting and discards it, so the context menus also advertise writes.

Use a shared write-availability check for the palette, context menus and dispatch. Include the session’s reported read-only state and refresh it when transaction settings change.

### 8. Medium — A deferred New row can follow a name to a replacement table

`app/update.blood:143–146, 158–165, 665–666, 690–696, 824–831`, `app/table.blood:253–260`

From a stale sidebar, choose New row after another window has replaced the table. Metadata is requested by the original OID, but a page mismatch starts name resolution. That overwrites the tab’s OID while preserving the queued action. A successful replacement page stages a row on the new table. Import can likewise open on the replacement. Saving still requires further action.

Store the requested OID with the deferred action. Clear the request on load failure or identity change and require a fresh choice.

### 9. Low — Copy name truncates valid routine identifiers

`model/objects.blood:29`, `app/context.blood:239–241`

For a routine named `"total(net)"`, Copy name returns `total` because the code splits the display signature at the first opening parenthesis. Return `proname` separately from the catalog and copy that field directly.

## Outcome

All nine were real and are fixed, with tests M1..M9 in `testkit/review12_tests.blood`. Each fix was taken out again to see a test of its finding fail.

1. Rename, drop, truncate and column changes go as one `DO` block (`app/ddl_guard.blood`): hold the object, compare the oid, act, compare again. Tables are locked with `LOCK TABLE`; views, materialized views and foreign tables by `ALTER … OWNER TO` their present owner. A schema or routine has no lock to take, so its catalog row is updated without changing anything, which makes any other rename or drop wait and fail. After a drop the picked oid must be gone; after a rename it must have the new name. Tested with a replacement made after the check, and with one committed while the statement waits for the lock. Vacuum, analyze, reindex and refresh keep the earlier check only: they do another table no harm, and most cannot run in a block.
2. A menu on a table without an oid offers no writes, a fixed dialog without one is refused, and so is a palette dialog filled in from such a tab. Column changes and schema drops from the palette carry the oid too; editing a name makes it the name that is meant.
3. `TRUNCATE TABLE ONLY` by default. The tables below are counted and named, and need a tick; partitions as well. If others joined since, nothing happens. Dropping a partitioned table names its partitions.
4. Stop ends the check at once in the app, and a late answer is ignored.
5. Definitions (views, tables, routines) are read with an empty search path for that one message on the catalog connection. The user's session is not touched.
6. The lit entry, the open submenu and a click go by the entry's key. One that is gone is no longer lit, and Return does nothing.
7. Menus, palette, dialogs and the grid ask the same question, `Win.locked`, which includes what the session reports. It is asked again after typed SQL that names such a setting, and when that transaction ends.
8. New row, Import and Export remember the oid they were chosen for. On another table, or after a failed read, they are dropped, with a word about it.
9. The routine's name comes from the catalog by itself.

Left as it is: an index is still dropped or renamed by the name typed in the palette's dialog.
