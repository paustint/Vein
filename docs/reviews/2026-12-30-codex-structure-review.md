# Review 17

Static review of the supplied snapshot. Paths are relative to `review17/pkg/`. Findings are ordered by impact.

## 1. The SQL field validator and the session can disagree about statement boundaries

`sqltext/token.blood:14–16,39–48`, `app/ddl.blood:190–205,217–220,471–473`, `app/ddl_guard.blood:111–124`

**Trigger.** Use a session with `standard_conforming_strings` off and enter a default expression containing ordinary string literals with backslashes before quotes. The validator always assumes the setting is on. A separator it classifies as literal text can fall outside the string when PostgreSQL parses the dynamic SQL. The one-statement protocol check covers the outer DO block. Its inner EXECUTE uses [PostgreSQL's SPI](https://www.postgresql.org/docs/17/spi-spi-execute.html), which accepts multiple commands. The checks on the original table do not establish what else ran.

**Fix.** Check the [string parsing setting](https://www.postgresql.org/docs/17/sql-syntax-lexical.html) inside the executing block and refuse raw SQL fields when it differs from the lexer assumption. Validate the complete inner statement against the expected operation and subcommand count with a PostgreSQL-compatible parser.

## 2. Dropping a parent column can erase data in an unreviewed child

`app/ddl.blood:169–175,241,261–266,417–422`, `app/ddl_guard.blood:98–111`

**Trigger.** Open Drop column on a parent table. Before confirming, attach a populated partition containing that column. The dialog checks the parent and never compares descendants for column operations. The lock uses ONLY, but the ALTER does not. [PostgreSQL recursively drops inherited columns](https://www.postgresql.org/docs/current/sql-altertable.html) even with CASCADE unchecked. The staged-edit check also overlooks child tabs.

**Fix.** Show the affected descendants, check their staged edits and verify the same descendant set under recursive locks before executing. Require renewed confirmation if the set changes. Use ONLY where the requested change can safely be confined to the parent.

## 3. Accepting an unchanged default can redirect future inserts to a different sequence

`model/catalog.blood:64,76–78`, `app/update.blood:125,647–649`, `app/ddl.blood:345–346,239,473–475`

**Trigger.** Give public and tenant schemas a sequence with the same name. Let the catalog connection see public first and set the writing session's search path to tenant first. Change default preloads the catalog's deparsed expression. Accepting an unqualified `nextval` reference unchanged can bind it to the tenant sequence because [regclass names resolve against the current search path](https://www.postgresql.org/docs/17/datatype-oid.html). The same mismatch affects prefilled user-defined types.

**Fix.** Deparse editable expressions and types with a transaction-local empty search path on the catalog connection so user objects are qualified. Avoid issuing a change when the prefilled value is unchanged.

## 4. A Structure menu can switch to another table when its original tab closes

`app/structure.blood:218,255`, `app/context.blood:490–499,791–806`, `app/ddl.blood:554–562`, `app/update.blood:178–182,2067–2088`

**Trigger.** Start a table rename that waits for a lock, hide its running dialog and open a column menu on that table's existing Structure view. Let the rename finish while the menu is open. Its tab closes and a neighboring table becomes active. The menu retains the column number but reconstructs actions using the new active tab. Choosing Drop can open a valid confirmation for the neighbor's column at that number. Confirming acts on the neighbor.

**Fix.** Store the originating tab ID, relation OID and structure revision in the menu target. Invalidate it on close or refresh and reject picks if the original target no longer matches.

## 5. Create index accepts a replacement column under the same name

`app/ddl.blood:242–245,331–332,429–434`, `app/ddl_guard.blood:82–88,101–105,111–122`

**Trigger.** Open Add an index for `email`. Another session renames that column to `old_email` and adds a new `email` before submission. The table OID still matches both checks. Create index captures no column numbers, so a unique index can be created on the empty replacement while the intended data remains unconstrained.

**Fix.** Retain the displayed column names, numbers and types for index creation. Lock the parent and verify the column mapping before building the index. For expressions, reject a changed table shape if the referenced columns cannot be identified reliably.

## 6. The palette's prefilled Create index bypasses the Structure target check

`app/palette.blood:244`, `app/ddl.blood:271–287,453–464,471–475`, `app/ddl_guard.blood:31–36`

**Trigger.** From an open table, choose Create index in the command palette and leave the prefilled schema and table untouched. Replace the table with a compatible same-named table before running. The palette path copies the names but captures neither table OID nor session for this operation. It sends the unguarded CREATE INDEX directly to the replacement. This also occurs with a unique index that changes which future writes succeed.

**Fix.** Bind a prefilled index target to the same table and session as the Structure action. Preserve that binding when editing the index name or expression. Resolve and verify a new target if the user changes the schema or table.

## Outcome

All six were real and are fixed. Tests S1 to S9 are in `testkit/review19_tests.blood`, one more S1 in `sqltext/token_tests.blood`; the fixes were taken out one by one and
the tests failed, but for the parts named at the end.

1. **Two readings of a string.** Text with a backslash in a plain `'...'` is run only when the block finds `standard_conforming_strings` on; otherwise nothing is done and the
   dialog says to write `E'...'`. Create table, which had no block, gets one for this. There is no PostgreSQL-compatible parser in Blood to check the inner statement with; the
   lexer and this check are what there is. Looking for other differences turned up one: `E'a'` continued on the next line by `'...'` keeps its escapes, which the lexer did not know (S1).
2. **Partitions and heirs of a column.** They are listed ("Changed with it"), their staged edits stop the change, the lock takes them in, and the block compares them. A typed
   name lists nothing, so it is refused when tables inherit from what it means (S2).
3. **Prefilled defaults and types.** Read with an empty search path, so they come with their schemas, and one left as it was is not sent (S3). Copy DDL gains from it too.
4. **A menu after its tab.** The menu keeps its tab and the number of the reading. It closes when either is gone, and gives no entries for another (S4).
5. **An index on a replacement column.** The block holds a SHARE lock and compares number, type and name of every column the text names, or of all where that cannot be told
   (the whole row, `U&"..."`, a name too long). The same for the type and `USING` of a column, and for a new column (S5).
6. **The palette's index.** Bound to the open table, connection and server like the others. A name typed instead is looked up when Run is pressed, and the block holds to that oid (S6).

Found while going over every other way to change a definition, and fixed:

- **TRUNCATE … CASCADE** did not say which tables it empties through foreign keys. They are named, their staged edits stop it, and the block fails if there are others (S7).
- **DROP … CASCADE** could take a table that inherits, or a column of another table (of a dropped type, or generated from the dropped column), without a word. Heirs are listed;
  anything else that holds rows or values makes it refuse and say what (S8). Views, constraints, defaults and functions go as the box says.
- **Typed names** in the palette (rename, drop, column changes) were sent without the guard, and a wrong kind went through: `ALTER INDEX` renames a table. They are looked up, refused when
  they are the wrong kind, and held to (S6).
- **A palette dialog prefilled from the open tab** did not ask whether the tab was read on the present connection, but for columns. Now all do.
- **New materialized view** put the schema's name in a comment, which a line break in the name ended (S9).

Without a test that fails: the connection check of prefilled dialogs other than a column's (they were compared by oid already), and the second look at a foreign table's heirs, which cannot be locked first.

Left as it is:

- An index renamed or dropped by a typed name goes by the name alone. In Structure it goes by oid.
- Functions, types and tables named in typed SQL are found by the session's search path, as in a query tab.
- CASCADE on a schema or function does not list the views, functions, sequences and types it takes; the box says "everything that depends on it".
- What a function's body uses, PostgreSQL does not record, so nobody can list it.
