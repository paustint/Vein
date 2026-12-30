# Fourth correctness review

## Findings, ranked

### P1 — Undo in the record sidebar can write the previous row's value to a different row

**Location:** `review4/pkg/app/draw_table.blood:300-304`, `review4/pkg/app/filters.blood:259-268`.

The field ID contains the column and page, but no row identity. When row 1 is changed from `one` to `two`, then the sidebar steps to row 2, whose value is already `two`, the UI reuses the same field state and its undo history. Pressing Cmd+Z in row 2's field emits row 1's old value, `one`, as an edit to row 2. The page check accepts it because both rows are on the same page. The PostgreSQL probe at `review4/pkg/testkit/review4_probe_tests.blood:50` applied these changes and found row 1 = `two`, row 2 = `one`.

**Fix:** Give each sidebar field a stable row identity in its UI key, including staged inserts, and carry that identity in `RecordField` and `RecordNull` actions. Validate it before staging an edit. Reset field caret and undo state when the record changes, even if the new value equals the previous field value.

### P2 — Review and confirmation display can show a different SQL string value from the one that runs

**Location:** `review4/pkg/app/viewer.blood:167-169`.

The viewer replaces every literal tab with four spaces and normalizes carriage returns before drawing SQL. It still copies and executes the original bytes. In the real PostgreSQL confirmation probe at `review4/pkg/testkit/review4_probe_tests.blood:4`, `UPDATE ... SET name = 'a<TAB>b'` appeared as `a    b` in the confirmation, then stored a tab in every row. A reviewer cannot distinguish that value from four spaces on screen.

**Fix:** Preserve the SQL's significant whitespace in the review display, or render tabs and carriage returns with explicit visible markers and a clear legend. Keep the rendered view tied to the exact text passed to execution. Add quoted literal cases to the review and confirmation tests.

### P3 — Generated columns offer edit controls that always refuse the edit

**Location:** `review4/pkg/app/draw_table.blood:289-304`.

The record sidebar shows a NULL button and text field for a nullable generated column because it checks only table editability and `NOT NULL`. The edit path then rejects both controls as generated. The PostgreSQL probe at `review4/pkg/testkit/review4_probe_tests.blood:129` confirmed that each control is visible, accepts a click or text entry, and stages nothing.

**Fix:** Check the column's `generated` metadata when drawing the record sidebar. Show its value as read-only and omit the NULL button and editable field.

## Verification

The targeted release run of `polish_tests.blood`, `dialog_tests.blood`, and the new throwaway `review4_probe_tests.blood` passed **21/21** tests against the local PostgreSQL server. The probes also verified normal edits across two rows, an empty table and empty query result, and a 1,600-column table with the record sidebar and column search. The existing split, palette, overlay, log, and long SQL dialog cases passed. All database fixtures were disposable.
