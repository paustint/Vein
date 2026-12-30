# Vein static review

Paths below are relative to `pkg/`. These are source traces and proposed regression cases. I did not run the app, tests or servers. The second section tracks the numbered findings in `docs/reviews/2026-12-29-antigravity-security.md`.

## Findings by impact

### 1. Switching dump formats can overwrite a different backup without asking

`app/update.blood:2234-2243,2356-2366`, `app/dump.blood:332-336`, `host/host.blood:500-505,771`

With both `orders.sql` and `orders.dump` present, run a plain dump to the first file. At the existing-file warning, switch to Custom and press Run. The toggle changes the suffix but leaves `replace` true and the warning naming the SQL file. Both existence checks now permit replacing the archive. A successful dump destroys the previous archive.

Bind approval to the exact resolved destination. Clear it and the warning whenever the format changes the path. Test with two existing files and require a second prompt for the archive.

### 2. Run at cursor can execute statements after a function definition

`sqltext/token.blood:234`, `sqltext/statement.blood:260-285,299-302`, `app/query.blood:159-180`

Put the caret in the first statement of this script and press Cmd-Enter with no selection.

```sql
CREATE FUNCTION public.begin() RETURNS int LANGUAGE sql AS 'SELECT 1';
SELECT 2;
```

[PostgreSQL permits BEGIN as an identifier](https://www.postgresql.org/docs/17/sql-keywords-appendix.html). The tokenizer classifies it as a keyword. After CREATE FUNCTION the splitter counts any top-level BEGIN as a body opener, including the name before the argument list. Neither semicolon ends the statement. The entire buffer goes through the usual confirmation and execution path, so a following write can run too.

Recognize a routine body only at a valid body position with the token pair BEGIN ATOMIC. Test the name above, a real atomic body containing CASE, and a caret in each adjacent statement.

### 3. Deleting a scratch file closes another window’s only unsaved copy

`host/host.blood:291-309`, `app/update.blood:2200-2206,2317-2325`, `app/files.blood:165-177`, `app/draw_dialog.blood:223-227`

Open the same scratch file in two windows. In B, let an autosave and its conflict copy fail, for example while the volume is full. B now has `unsaved = true`. Once deletion is possible, delete the file in A. The prompt only names the disk file. The success handler removes every matching tab, bypassing the unsaved check at `app/update.blood:184`. B loses its buffer.

Check all affected windows before deletion, wait for pending saves and detach dirty buffers into untitled tabs on success. Recheck at completion in case B typed while the prompt was open.

### 4. Copy as UPDATE can change an unselected primary key

`app/draw_dialog.blood:52-57`, `app/table.blood:574-598`, `sqltext/format.blood:280-301`

Stage an ID change from 7 to 8, select only the name cell and copy as UPDATE. The code prepends ID for the predicate but also passes its edited value to the SET builder. The copied statement sets ID to 8 as well as name where ID is 7. Conversely, selecting only the changed ID fails the non-key check and reports a missing primary key.

Pass the selected write columns separately from the original predicate keys. Include a changed key in SET only when selected, and check for an empty SET after building it.

### 5. A failed fetch advances the page and can skip 300 rows

`app/table.blood:206-212,233-238,275-295`, `app/update.blood:599-622`, `app/draw_status.blood:25-34`, `model/browse.blood:159-161`

Sort a table of 1,000 rows, then let Next fail with a statement timeout in autocommit. An error appears, but the status says 301–600 over rows 1–300. Next is still enabled from the old result. It advances to OFFSET 600, skipping the failed page. A failed filter or sort similarly leaves the requested query paired with old editable rows. A subsequent staged edit rebuilds the old grid with the new sort markers and offset (`app/table.blood:167-171`).

Keep the requested query and cursor stack with the load job. Publish them together with the matching successful page. On failure keep the last successful query and offer retry. Keep failed filter input as a draft.

### 6. A stale connection editor can overwrite a newly created profile

`app/conns.blood:60-68,87-106,110-115,136-141`, `app/update.blood:1753-1755,2321`

Edit profile A in window 1. In window 2 rename A to B and create a different A. Save the old form without changing its name. The clash check accepts the editing name and the save loop replaces the new A. Delete dialogs also retain an array index, so removing an earlier profile in another window changes the target of an open dialog (`app/draw_dialog.blood:230-235`).

Give profiles stable IDs and revisions. Require the version loaded for edit or delete to still match, otherwise refresh the form and ask the user to review the intervening change.

### 7. Selecting the same import file again stages stale rows

`app/update.blood:2035-2040,2054-2065`, `app/import.blood:60-64,81,140,185-189,261-265`

Preview a CSV, correct it on disk, then use Browse again to select the same path. The picker sends Import immediately. The old plan still matches by tab and path, so this stages the cached text without reading the correction or showing a fresh preview. Separately, a delayed read carries only a tab and text. The handler labels it with the current dialog path, even if that has changed (`host/host.blood:513-514`, `app/update.blood:2078-2087`).

Make Browse always start a new preview. Invalidate the plan on path changes, correlate responses by dialog, tab, path and request ID, and reserve staging for explicit acceptance of the displayed preview.

### 8. Copying mixed staged inserts turns defaults into explicit NULLs

`app/table.blood:111-129,462-475,613-625`, `sqltext/format.blood:58-64`

Create two new rows with distinct names and a nullable status column defaulting to 'pending'. Leave status unset on one and type 'ready' on the other. Copy both whole rows and paste. Status stays in the header because one row supplies it. The unset cell becomes an empty unquoted field and pastes as SQL NULL, suppressing the default.

Preserve per-cell omission in an internal clipboard representation. For plain TSV, warn or refuse a mixed selection that cannot preserve defaults. Test omitted, explicit NULL and empty text together.

### 9. JSON export loses the difference between JSON null and SQL NULL

`runtime/export.blood:66-72`, `sqltext/format.blood:146-156`, `sqltext/json_rows.blood:120-128`, `app/import.blood:62-64,210`

Export two rows containing a JSONB literal null and a database NULL. Both become the same JSON token. Import maps both to SQL NULL even with raw JSON mapping. The import label describes that convention, but the distinction is already gone at export.

Offer a lossless mode that encodes JSON columns as serialized strings with SQL NULL reserved for the bare null token, and decode those strings explicitly on import. Warn about the ambiguity in ordinary JSON mode.

### 10. SQL export and import cannot restore GENERATED ALWAYS identities

`model/catalog.blood:54,118,186-194`, `app/update.blood:1256-1259`, `runtime/export.blood:54-58,75-79`, `sqltext/format.blood:252-258`, `app/import.blood:148-154`, `model/edits.blood:305-315`

Export a table with an integer GENERATED ALWAYS AS IDENTITY key to SQL and replay it into an empty copy. Identity is distinct from a generated expression, so the key is included with a literal value. The emitted INSERT lacks the [required identity override](https://www.postgresql.org/docs/current/sql-insert.html). Mapping that key from CSV has the same problem. Copy DDL also omits the identity declaration entirely.

Retain the actual identity mode from attidentity. Emit it in DDL. For explicit identity preservation use OVERRIDING SYSTEM VALUE and tell users about sequence synchronization. Allow omitting the key for newly assigned IDs.

### 11. Exclude this value also hides NULL rows

`app/draw_dialog.blood:63-64`, `app/filters.blood:128-145`, `model/browse.blood:85-100`

With red, blue and NULL visible, exclude red. Only blue remains. Both the single-value inequality and multi-value NOT IN give [unknown for a NULL operand](https://www.postgresql.org/docs/current/functions-comparison.html), so the WHERE clause drops those rows too. Counts and exports inherit the same filter.

Use IS DISTINCT FROM for the cell exclusion action and include an IS NULL alternative for a list of non-null values. Keep ordinary SQL operators for explicitly chosen comparison filters.

### 12. Exact count survives a successful insert or delete

`app/update.blood:624-634,895-899,1070-1074`, `app/apply.blood:191-201,209-218`, `app/draw_status.blood:26-34`

Count ten rows, insert one and apply. The apply reloads the page directly, bypassing the count reset in `reload_tables`. The last-page range can say 11 while the Count button still says 10. Ordinary Reload after an external change also preserves the count.

Invalidate the count and its pending job on apply and explicit reload. Fetch again only on request.

### 13. Palette navigation can expand an invisible schema

`app/palette.blood:250-256`, `app/schemas.blood:23-29,120-137`, `app/draw_side.blood:54-57,67-76`

In a long schema list, enable pinned-only and choose an unpinned schema via Cmd-P. The palette offers it, but Reveal clears only the text filters. The schema expands without a visible row or cursor. Hidden schemas and the Queries sidebar produce the same symptom.

Switch to the schema list and temporarily reveal the target before calculating its cursor and scroll position. Preserve saved pins and hidden preferences.

### 14. An established SSH tunnel that exits leaves its status and log behind

`host/tunnel.blood:56`, `host/host.blood:819-847`, `app/update.blood:868-874`

After a successful connection, let SSH exit unexpectedly. Its wrapper writes a status file and exits. The watcher skips ready tunnels before reading status. When libpq reports the loss, close writes a stop file and removes status, but the wrapper is gone and cannot remove the log or stop file. Repeated reconnects accumulate files with distinct prefixes.

Monitor exit status after readiness. Reap finished tunnels and remove all side files on confirmed exit, including when database loss arrives first. Route session loss through the existing disconnect handling.

## Recheck of the earlier security review

Seven items remain open and four have partial fixes. Status describes the code present in this snapshot. Conditional behavior such as compiler optimization, filesystem permissions and the installed libpq build was not measured.

### High impact

**14 — Open. SQL safeguards.**

- `app/query.blood:20-28,48-56,117-123` still opts out of automatic BEGIN for any token named concurrently. An ordinary write using that word as an identifier in an idle manual session can therefore autocommit. Recognize only statement forms that require execution outside a transaction.
- `app/ddl.blood:52-54,97-105,168-174` still classifies drops by the selected operation. A compound ALTER entered through Add Column can include a drop without the specific warning. Production still has a general confirmation. Inspect the complete generated statement and reject unexpected subcommands.
- `sqltext/statement.blood:158-178,189-205` and `app/query.blood:32-44` still miss a MERGE delete action in the specific hazard check and treat SET as a read. Production catches MERGE through the generic write check. Classify MERGE actions and changes to transaction read-only settings explicitly.
- `app/filters.blood:158-167,182-186`, `app/table.blood:187-200`, `app/update.blood:1074,1262` still clear the restored guard on history replay. A remembered predicate calling a write-capable function is sent without the read-only request. Retain the guard for history and enforce it consistently on page, count and export, refusing execution when it cannot be enforced.

**5 — Open. TLS policy and URL precedence.** `model/profiles.blood:25,99-104,156-159`, `sqltext/conn.blood:107-108`, `app/draw_connect.blood:13-19`, `app/draw_side.blood:395-403`. The picker explains modes, but new profiles still default to prefer and the connected indicator reports no negotiated protection. A later ssl=true still replaces explicit verify-full with require. A root path is forwarded, but does not itself select verification. Resolve explicit modes before aliases, reject conflicting inputs, default remote sessions to verified TLS and show negotiated encryption separately from the configured verification policy. See [libpq TLS modes](https://www.postgresql.org/docs/current/libpq-ssl.html).

**6 — Open. Dump names and DDL provenance.** `app/dump.blood:206-207` puts the database, schema or table name directly into the suggested path. A slash inside a quoted object name changes the destination directory. Generate one safe filename component. `model/catalog.blood:183-210` and `app/update.blood:1000-1004` copy server-supplied types, defaults and definitions as executable text. Show the complete DDL with its origin before copying and validate each fragment against its expected grammar. Counting semicolons alone cannot establish that a definition is safe.

**7 — Open. Memory limits.** `sqltext/json_rows.blood:76-99` still expands sparse objects to rows times distinct keys. A file where each row introduces a different field grows quadratically. Enforce column and total-cell budgets before expansion, or keep sparse rows. `app/jobs.blood:58-59,68-70`, `runtime/driver.blood:162-165`, `pq/pq.blood:101-116,246-247` still start parameterized page and catalog reads with cap zero and allocate buffers from field lengths. Enforce budgets during receipt, including bytes and column counts, and fail visibly without displaying truncated editable values. A SQL LIMIT alone cannot bound a large cell.

**12 — Partial. Secret handling.**

- Saving a profile with sensitive startup SQL or options still serializes them. Copy URL still retains options. See `app/conns.blood:54-55`, `app/session.blood:87`, `model/profiles.blood:69-74,138-144`, `sqltext/conn.blood:185,220-226`. Separate secret values from persisted settings and omit sensitive options from shared URLs.
- `host/host.blood:63,98-104,304,317` now requests 0600 for new conflict copies and preserves existing modes. New ordinary scratch SQL still requests 0644 subject to umask. Use 0600 for new scratch files and 0700 for new app-owned scratch directories.
- `runtime/driver.blood:114` and `sqltext/secret.blood:5-11` still use a short substring list. HMAC and API key assignments can be logged literally. The earlier pgp_sym_encrypt and pgp_sym_decrypt examples already match the substring `crypt(` when written without a space. Use token-aware literal redaction and cover whitespace variations.
- `app/conns.blood:99-104` clears the old account reference when unchanged. Clearing a loaded password and saving that profile leaves the Keychain entry. Track explicit removal separately from an unloaded password and account for profiles sharing the entry.

### Other remaining issues

**10 — Partial, build dependent.** `pq/shim.c:203-236` uses the modern cancel API under LIBPQ_HAS_ASYNC_CANCEL. Older builds retain the legacy path. Require a capable build for encrypted cancellation or disclose the fallback. The five missing environment mappings are now present at `app/dump.blood:172-182,238-244,332-334`. Actual support depends on the installed tools.

**11 — Partial.** `host/host.blood:632,687,740` includes PID, time and counter in tool and finder prefixes, addressing the reported counter collision. Password-authenticated runs still put PGPASSWORD in the child environment (`host/host.blood:746`). Use a private short-lived passfile with cleanup. The final move and removal still accept relative paths beginning with a dash as options (`host/host.blood:762-771`). Normalize operands to absolute paths and use explicit option termination.

**17 — Partial.** The picker restricts normal choices, but an empty sslmode from a URL still passes validation and reaches the connection and tool settings (`app/conns.blood:43-45`, `app/update.blood:298`, `model/profiles.blood:99,157`, `app/dump.blood:176`). Reject empty modes across save, test, connect and tool launch. The exact fallback depends on the client. At `host/host.blood:416-425`, usernames a_b and a:b still produce the same cache filename for otherwise identical accounts. The embedded account check at `app/update.blood:2423-2428` prevents displaying the wrong cache, but saving one evicts the other. Hash the full account for the filename and keep the check.

**15 — Open.** `sqltext/format.blood:51-88` and `runtime/export.blood:62-64` apply delimiter quoting only. A text cell containing `=1+1` can be interpreted as a calculation by a spreadsheet. Offer a clearly labeled spreadsheet-safe mode for text and headers alongside exact round-trip output.

**13 — Open.** `host/host.blood:51-57,651-658` and `host/tunnel.blood:56` still create the config directory before attempting permission changes, discard chmod results and inherit the process umask for redirected files. On a first launch with permissive defaults or failed chmod, privacy is unconfirmed. Create the directory privately, check its permissions and set umask 077 before shell redirections.

**16 — Open as hardening.** `pq/shim.c:107` still uses ordinary memset immediately before free. Use a guaranteed wipe. `pq/pq.blood:201-207,254-256` narrows lengths and counts, and `pq/shim.c:165-182` checks header availability without validating each payload against remaining bytes. Reject oversized values before packing, allow only the designated NULL sentinel, and require complete records before sending. These are missing guarantees. Static review does not establish an optimized-away wipe or a malformed buffer from normal UI use.

## Outcome (2026-12-30)

Each was checked against the code first. None of the 14 was unreal. Tests are in `testkit/review10_tests.blood` unless another file is named.

| # | | What was done |
|---|---|---|
| 1 | fixed | A new path or format takes back the permission to replace and its warning |
| 2 | fixed | Only `begin atomic` opens a body. Unit tests in `sqltext/statement_tests.blood` |
| 3 | fixed | Text that is only in a tab stays, without a file; the question says so. A save on its way is waited for |
| 4 | fixed | Only selected columns are set. A key alone that did not change is "nothing to set" |
| 5 | fixed | The query on screen is the one its rows answer; Try again asks for the failed one. A failed filter stays as a draft |
| 6 | fixed | By name and content rather than IDs (DECISIONS 57) |
| 7 | fixed | Choosing or changing the path drops the preview; an answer to an older question is ignored |
| 8 | fixed | Plain text refuses such a mix and says why; INSERT writes DEFAULT |
| 9 | fixed | Exact JSON for export, and the matching choice on import. The plain form warns |
| 10 | fixed | DDL, SQL export, INSERT copy, import and apply know the identity's mode. The sequence is not moved, which is said |
| 11 | fixed | DECISIONS 56. Also in `browse_tests` and `review6_tests` |
| 12 | fixed | Apply, reload, refresh and reconnect forget the count |
| 13 | fixed | The schema is listed until the list is filtered or its settings change; pins and hidden ones stay as saved |
| 14 | fixed | A tunnel that ends is noticed within a second, disconnects with ssh's words, and leaves no files |

Security recheck:

- **14 fixed.** `concurrently` counts only in the statements that need it; schema changes refuse a second one in their fields and are checked whole; MERGE … DELETE asks;
  a read-only connection refuses `set … read write` and its like; WHERE history keeps the read-only guard. A name put together at run time, or a function that writes, is still not seen by the text checks.
- **5 partly.** Explicit modes win, contradictions are refused, nothing is lowered without a word. Left open by request: the default for new connections stays `prefer`. Left open: showing what was negotiated.
- **17 fixed** for the empty mode, in save, test, connect and dump. Left open: two accounts can share a catalog cache file; the wrong one is never shown, it is only read again.
- **6 fixed** for file names. Left open: DDL shown with its origin before it is copied; it is only put on the clipboard, never run.
- **12 partly.** New query files are 0600 and a new scratch folder is private; a password taken out leaves the Keychain. Left open: secrets inside startup SQL and `options`, and literals in the log beyond the word list.
- **13 partly.** Programs and tunnels run under umask 077, and the config folder is closed at every start. Left open: refusing to go on when that fails.
- **15 left open.** A spreadsheet-safe mode has to change text and be marked as such in copy, export and import; that is a feature, not a small fix.
- **7, 10, 11, 16 left open.** Outside what was asked: memory limits while receiving, the old cancel path of an old libpq, a passfile instead of PGPASSWORD for child programs, a guaranteed wipe.

From `2026-12-30-antigravity-gaps.md`: Enter and a double click on a long, multi-line or JSON value open the viewer where the cell cannot be edited, and Review, Confirm and value viewers take the keyboard. **Fixed.**
