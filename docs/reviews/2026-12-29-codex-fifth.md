# Fifth correctness review

## Findings, ranked

### P1 — Keep mine can apply an old edit to a newly inserted row that reused the key

**Location:** `review5/pkg/app/conflict.blood:17-23,67-73`; `review5/pkg/model/edits.blood:244-272`.

After an apply conflict, the app reads the current row by primary key and rebases the staged edit to its new `xmin`. It cannot tell an update from a delete followed by an insert with the same key. In the PostgreSQL probe at `review5/pkg/testkit/review5_probe_tests.blood:168`, Alice's row `id=1` was deleted and Bob's row inserted as `id=1`. Keep mine then applied Alice's staged `x` edit to Bob's row. The conflict bar describes the row as changed and shows only the edited column, with no indication that this may be a replacement entity.

**Fix:** Do not rebase an old edit onto a row found only by a reused key. Where stable row identity cannot be established, require a fresh read and a new edit, or present the complete current row and a distinct, explicit overwrite action that warns the key may now name another row.

### P1 — Undo followed by Save changes a NULL cell to an empty string

**Location:** `review5/pkg/app/cell_editor.blood:46-54,190-202`.

`CellText.changed` treats any revision of an originally NULL cell as a change, even when Undo returns the editor to its initial empty state. In the PostgreSQL probe at `review5/pkg/testkit/review5_probe_tests.blood:4`, typing `temporary`, undoing it, and pressing Stage change replaced SQL `NULL` with `''` after Apply. The editor looked empty again before Save.

**Fix:** Compare the effective value with the original after undo, including NULL and DEFAULT state. Make setting an empty string from NULL an explicit action so an empty editor after Undo means no change.

### P1 — An automatically rolled-back plain read can lose expected effects and retain hidden ones

**Location:** `review5/pkg/app/query.blood:107-113`; `review5/pkg/sqltext/plain_read.blood:14-45`; `review5/pkg/runtime/driver.blood:211-214`.

`SELECT * FROM view` is classified from its visible text as a plain read, even when the view calls a function with effects. Manual mode then runs it in `BEGIN READ ONLY` and rolls it back without telling the user. The PostgreSQL probes at `review5/pkg/testkit/review5_probe_tests.blood:28,55,74,188` found four outcomes: a view's session setting appeared changed in its result but reverted afterward; a successful insert into an existing temporary table was rolled back; a session advisory lock remained held while the app showed Idle; and a temporary sequence advanced from 1 to 2 despite each read being rolled back. The wrapper therefore neither preserves all expected effects nor makes the call side-effect free.

**Fix:** In manual-commit mode, run user SQL in the user's transaction by default. Offer the transient read-only transaction as an explicit choice with its rollback behavior stated. SQL text alone cannot certify what a view, operator, cast, or function will do.

### P2 — Replace All rewrites unrelated line endings in a `.sql` file

**Location:** `review5/pkg/app/find.blood:143-166`; `review5/pkg/editor/state.blood:173-230`.

Replace All constructs the replacement from `text_lf()` and inserts it over the whole document. That rebuilds the editor's line-ending map, so a file with CRLF, LF, and CR endings becomes all CRLF even when the search matches one word. The disk-file probe at `review5/pkg/testkit/review5_probe_tests.blood:123` confirmed the exact bytes changed outside the match.

**Fix:** Apply replacements at their matched spans while preserving line-ending metadata for untouched lines, grouping the edits into one undo step and one file save. Alternatively add a bulk replace operation that maps each original line ending into the result.

### P3 — Replace All stops at the match display limit

**Location:** `review5/pkg/app/find.blood:5,22-38,143-168`.

The same 10,000-match cap controls both highlighted matches and the Replace All operation. With 10,001 `a` characters, the probe at `review5/pkg/testkit/review5_probe_tests.blood:101` clicked All and found the final `a` unchanged. The message warns only afterward that there may be more.

**Fix:** Cap only UI highlighting. Scan the entire document for Replace All, or label and confirm the action as replacing the first 10,000 matches.

## Verification

The release run of `usability_tests.blood`, `statement_tests.blood`, and the nine new disposable probes passed **39/39** tests. Existing conflict, find/replace, and multi-line editor cases passed. A separate probe at `review5/pkg/testkit/review5_probe_tests.blood:150` confirmed that a direct edit to a cell with mixed CRLF, LF, CR, tab, and Unicode content preserved its other bytes. The probes used disposable local PostgreSQL databases and scratch files.
