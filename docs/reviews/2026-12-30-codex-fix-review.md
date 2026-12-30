# Review of CHANGES.diff

Static review of ``. Paths below are relative to `pkg/`. The triggers are derived from source. No servers or tests were run.

## 1. Run at cursor can still include the next statement

`sqltext/token.blood:235,239`, `sqltext/statement.blood:298-316`, `app/query.blood:193-198,213-223`

Put the caret inside this function with no selection and press Cmd-Enter.

```sql
CREATE FUNCTION f() RETURNS integer LANGUAGE SQL
BEGIN ATOMIC
  SELECT 1 AS case;
END;
SELECT 2;
```

[PostgreSQL allows keywords as column labels after AS](https://www.postgresql.org/docs/17/queries-select-lists.html). The new BEGIN ATOMIC check opens the body correctly, but the splitter counts the label CASE as an expression opener. END brings the depth back to one. The function and the following statement become one run target. A following write can therefore run with the definition. The reverse error occurs with `AS end`, which closes the body early.

Track expression CASE and its END separately from labels and qualified identifiers. Test both aliases alongside a real CASE expression and verify the target at each caret position.

## 2. A stale delete prompt can remove a replacement query and close its tab

`app/update.blood:2376,2407-2416`, `host/host.blood:353-356`, `app/files.blood:174-200`, `app/query.blood:353-359,377-385`

Start with only `query-1.sql`. Open its delete prompt in A. In B, rename it to `keep.sql`, create a new scratch tab and type until the new `query-1.sql` is saved. Confirm the old prompt in A. Rename updates tabs but leaves A’s prompt bound to the old path. The host removes the new file and the new deletion handler closes B’s clean tab. The unsaved-buffer protection cannot recover that query.

Invalidate outstanding delete prompts across windows on rename, removal or replacement. Bind confirmation to the file version observed when asking and recheck it before removal. Close only tabs attached to that version.

## 3. A restored form can still overwrite a newer saved profile

`app/session.blood:120-124`, `app/state.blood:240-245,252-255,932-948`, `app/conns.blood:71-77,89-107,135-141`

Restore a window with a saved connection and an open tab. In another window change that profile’s startup SQL or environment and save, keeping its name, folder and account. Return to the restored window, open its connection form and save a colour change. Restore rebuilt the form without the editing name or mark. The version check exits early, the same-account exception allows the collision, and saving by name replaces the newer settings.

When restoring an existing profile, bind the form to the name and mark of the saved session snapshot. Require explicit replacement if an unbound form collides with an existing entry.

## 4. A password-only change is silently undone by another window

`model/profiles.blood:69-75,183`, `app/conns.blood:111-115,135-143`, `dbx/main.blood:211-214`

Load the same saved profile in A and B. Change only the password in A and save. Change only the colour in B and save. The serialized profile mark excludes the password, so the check passes. B sends its old, untouched password to Keychain and replaces the new one. Clearing the password in A can similarly be undone.

Track whether the user actually edited the credential and skip credential writes for unrelated changes. Use a separate per-account revision for conflicting credential edits, keeping secrets out of profile marks.

## 5. Filling the form from a password-free URL can delete the saved password

`model/profiles.blood:137-144,162`, `app/update.blood:468-473,1825-1830`, `app/conns.blood:116-124`

Load a saved profile with a password and no SSH, fill the form from its own copied URL and save. The URL intentionally omits the password. Applying it retains `kept_for` but assigns an empty password. For a sole profile on the account this emits DeletePassword, even though the user never cleared the password field.

Preserve the distinction between an omitted password and explicit removal. Only remove a credential on an intentional clear. When changing accounts, leave the new account’s password unloaded unless supplied.

## 6. A history entry can lose its read-only setting before first use

`app/draw_table.blood:57-61`, `app/filters.blood:161-175,179-187`, `model/prefs.blood:142-153`, `app/table.blood:189-190,236-237`

In A, use Up in the WHERE box to recall the latest clause. Before pressing Enter, apply a different clause for the same account and table in B. That moves the shared history entries. A compares its unchanged text to the new occupant of the saved index, concludes the text was typed and clears the guard. A recalled predicate that calls a function can now run with write access on its first use.

Keep the recalled text and its origin with the draft. Use the index only for navigation. Clear the guard on a user edit or deliberate second application as described in the guide.

## 7. A failed filter can leave a count or export for different rows

`app/table.blood:195-208,222-239,712-720`, `app/update.blood:646-655,1099-1102,1280-1294`, `app/draw_table.blood:85-95`

Show all rows, apply a restrictive filter and click Count while the page read is waiting on a lock. Let the page time out in autocommit, then release the lock so the queued count succeeds. Fallback restores the unfiltered query but retains the filtered count job. Its result is labeled “in total” for the restored grid. Export queued during the same wait also keeps the failed filter. The chips switch to the pending query before the rows change.

Keep pending requests separate from the displayed query. Bind chips, count, export and their read-only settings to the displayed snapshot, or disable these actions during replacement. Invalidate counts associated with a failed request.

## 8. Confirming an Exact JSON overwrite with Enter switches to ordinary JSON

`app/update.blood:737-740,1290-1294,2317-2320`, `app/draw_dialog.blood:97-105`, `runtime/export.blood:73-76`

Export a JSONB column containing both JSON null and SQL NULL to an existing `.json` file using Exact JSON. At the replacement prompt press Enter. Both export paths reconstruct the dialog with just the tab, path and replacement flag. Enter infers ordinary JSON from the suffix, so the replacement file loses the distinction the user explicitly asked to retain.

Carry the original format through both file-exists responses. Show it in the confirmation and use it for Enter. Test both a streamed table and a buffered query result.

## 9. Try again consumes a metadata failure without issuing a request

`app/update.blood:114-126,586-600,1098`, `app/table.blood:195-198,212-219,229-230`, `app/draw_table.blood:112-116`

Open a table for the first time and let its column or key catalog query time out. The Keys handler sets a failed request and shows Try again before metadata exists. Clicking it consumes the failed request, then load_page returns immediately because metadata is absent. The button disappears and the table stays empty.

Record which load stage failed. If metadata is missing, restart the catalog load and continue to the saved page query after it succeeds. Retain retry state until a request has been dispatched.

## 10. The function source viewer opens without keyboard focus

`host/host.blood:544-545`, `dbx/main.blood:89-98`, `app/state.blood:881-883,896-899`, `app/update.blood:690-695,1428-1434,1462-1468,2588-2589`

Open a long function from the sidebar, then press Page Down without clicking the viewer. The database reply opens the Value dialog using the connection’s window. The focus code looks up the outer message’s window, which the host sets to zero. The runner selects a delivery slot but forwards the original message, and real window IDs start at one. No focus command reaches the viewer. Dump output also falls outside the new focus logic because viewing omits Dump even when it renders a viewer (`app/draw_dialog.blood:297`).

Route result messages and focus commands to the owning window using the connection key. Detect when dump output first becomes visible. Test keyboard scrolling immediately after asynchronous delivery in a second window.

## Outcome

Each was checked against the code first; all ten were real. Tests are in `testkit/review11_tests.blood` and, for 1, in `sqltext/statement_tests.blood` too.
Taking a fix out makes its test fail.

| # | | |
|---|---|---|
| 1 | fixed | Every statement of a body ends in `;`, so only an END after one, or right after ATOMIC, closes it. CASE is not counted at all |
| 2 | fixed | The question holds which file it is about (DECISIONS 68). A rename, a removal or a new file of that name takes it back in every window; a file written meanwhile is refused. A tab with other text than the deleted file stays |
| 3 | fixed | A restored form is bound to the connection as the session knew it. A form bound to none asks once before it replaces one of the same name (DECISIONS 69) |
| 4 | fixed | Only a typed password is written, or one whose account changed. A newer one from another window is asked about once (DECISIONS 66) |
| 5 | fixed | A URL without a password keeps the one of the same account; another account starts without. Only taking it out by hand removes it. Moving a connection to another account still drops the old account's password when nothing else uses it |
| 6 | fixed | The recalled text is kept with the draft; the history index only steps |
| 7 | fixed | Chips, filter number, Count, Export and paging ask the query on screen (DECISIONS 67). A count is forgotten when rows of another filter arrive |
| 8 | fixed | Both roads carry the format; the question names it and Enter uses it. The question also takes the keyboard, which it did not |
| 9 | fixed | Try again reads the columns and key first when they are missing, and stays until something was sent. A failed lookup of a restored tab offers it too; that lookup has no test of its own |
| 10 | fixed | The answers' window was put right with the right-click menus; now tested in a second window. What a dump or restore says takes the keyboard when it is more than a line |
