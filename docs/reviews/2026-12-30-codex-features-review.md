# Review 12

Static review of `CHANGES.diff` and the current source. Paths are relative to `pkg/`. Findings are ordered by impact.

### 1. High — Switching can run startup SQL against the wrong database

`app/state.blood:1044–1049, 1074`, `app/conns.blood:10`, `app/update.blood:387, 611–616, 1228–1230, 2366–2372`

If the server has both `"sales "` and `"sales"`, choosing the first in either window mode connects to the second. The switcher puts the exact catalog name through the editable form’s whitespace trimming. The copied profile’s startup SQL then runs automatically on that unintended database.

Preserve catalog names byte for byte through connection setup. Verify the actual database against the requested name before issuing startup SQL or enabling Run.

### 2. High — Return can switch to a different database after a late search reply

`app/palette.blood:213–216, 329–351`, `app/update.blood:2112–2122, 2421–2424, 2430–2439`

With the database list loaded, open More Databases and arrow down to the second matching database while the table search is pending. Even an empty search result resets the selection to zero. Return now executes the first switch command, including that connection’s startup SQL.

Skip table searches for database-only lists. Preserve the highlighted action by command and exact database name across asynchronous updates. Clear the selection if that action disappears.

### 3. High — Session restore can use a password from a different SSH destination

`app/session.blood:122–139, 162–166`, `app/update.blood:3235–3242`, `model/profiles.blood:89–92`

Keep a window open through one SSH jump host. Change the saved profile with the same name to another jump host, keeping the same database host, port and user. On restart the account keys differ precisely because the routes differ. Restore treats that difference as a database switch, reads the new profile’s password and uses it to connect through the old window’s route.

Persist the originating account when opening a sibling database. Require an exact match of the server, role and SSH route before reusing its password. If the profile changed, request a fresh connection choice.

### 4. High — A pending standalone BEGIN escapes the switch confirmation

`app/jobs.blood:26–30, 52–54`, `app/update.blood:393–415, 2350–2365, 3026`, `runtime/driver.blood:256–260`

On a slow connection, issue Begin Transaction, queue a write from a query tab, then switch using an already loaded database list before the BEGIN reply reaches the UI. The window still reports idle. The pending check recognizes BEGIN only inside a multi-statement job. The switch closes the old link, abandoning the queued work or rolling back the transaction without the warning used for a combined batch.

Include pending standalone transaction openers in the switch guard. Wait for their outcome and recheck the transaction and queued work before replacing the connection.

### 5. High — Commenting a selection can leave its first write executable

`editor/state.blood:484–494, 520–534`, `app/query.blood:188–198, 213–228`

Select two lines starting at the first letter of an indented INSERT, followed by an unindented SELECT. Toggle comments. The common indentation is zero, so the first comment marker goes before the selection. Both lines look commented, but the selection still starts at INSERT. Run and Run All both send the selection, which leaves the first statement active and comments out only the second.

When adding comments to a selection, extend its leading endpoint to include the first inserted marker, preserving selection direction. Test the resulting Run target with mixed indentation and reversed selections.

### 6. High — Right-click Copy can turn one cell into new rows on paste

`app/context.blood:322–332`, `app/update.blood:1011–1014, 1312–1321, 1409–1428, 1795–1822`, `app/table.blood:566–582, 628–634`

Right-click an unselected cell containing the two lines `note` and `hello`, then choose Copy. Paste into an existing cell of a table with a writable `note` column. The context menu copies bare text without recording the single-cell origin that keyboard Copy records. Paste reads the first line as a TSV header and stages an insert with `note = hello`. The intended cell stays unchanged. Applying still requires review.

Use one clipboard path for keyboard and menu copies. Record whether the payload represents a scalar or rows, clear stale metadata on subsequent copies, and preserve embedded line endings and tabs for scalar paste.

### 7. Medium — A sorted result can highlight one row and copy another

`app/results.blood:101–106`, `app/update.blood:1347–1349, 1827–1834`, `grid/draw.blood:150–155, 203–204, 228`, `grid/update.blood:64–65, 607–610`

Select the first result row and sort so that it moves to the third position. The app reconciles only table grids before drawing. The query grid still highlights position one in the new order. Press Cmd-C without moving the pointer. The key handler first reconciles by row ID, moves the selection to position three and copies that row. Filtering can similarly leave a stale highlight or scroll position until the next input.

Settle query grids against `query.data` immediately after each arrangement, before drawing or dispatching another action. Test copying immediately after sorting without clicking the row again.

### 8. Medium — Autocomplete rescans the schema cache quadratically per keystroke

`app/complete.blood:127–136, 230–244, 288–297`, `model/catalog.blood:293–305, 316–320`, `app/update.blood:3428–3433`

Connect to a catalog with thousands of schemas and type a qualifying prefix. The cache contains every schema, including unopened ones. For each schema, completion calls `relations_of`, which scans the same list from the beginning. With 10,000 schemas, that is roughly 50 million name comparisons per refresh even when no relations are cached. The 60-item suggestion cap applies after this work.

Iterate each cached schema’s relations directly. Index qualified lookups by schema and cache the searchable candidates until catalog contents change.

## Outcome

All eight were real and are fixed, with tests F1..F8 in `testkit/review14_tests.blood`. The fixes were taken out one by one to see the test of each finding fail.

1. A database picked from the list keeps its name to the byte, blanks at the ends too; only what is typed is trimmed. After connecting, the session is asked for `current_database()` first. On another answer it disconnects: no startup SQL, no reads, Run stays off. Typed and saved connections are not compared, since a pooler may know a database by another name.
2. The palette remembers which entry the arrows went to, not its place. A late search leaves it lit; if it is gone, nothing is lit and Return does nothing. "Switch to database", "Open database" and "Open connection" no longer search for tables.
3. The session file keeps which account the password came with. After a restart only that very account will do, with the same host, port, user and jump host. If the saved connection was changed since, nothing is read or connected, and the form says why.
4. Any BEGIN that has not answered counts, alone or among others, so switching, disconnecting, closing and quitting ask. Connecting from the form refuses. When a statement ends while the question is open, the switch is dropped, and choosing it again meets the open transaction.
5. The selection takes in the first `--` when it began behind it, in either direction, so Run and Run all send comments.
6. Everything that copies goes through one function, which says whether it was one cell's value. Tabs and line ends come back as they were; copying anything else forgets the value.
7. Result grids are settled after every update, as table grids are, so the lit row is the copied one.
8. Completion looks at each cached relation once, only in the schema named before the dot, and drops what cannot match before building anything. With 30,000 schemas: 1 ms, was 3.5 s (debug build).
