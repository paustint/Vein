# Review 13

Static review of the supplied snapshot. Paths are relative to `review13/pkg/`. Findings are ordered by impact.

## 1. A saved-query menu can delete a file in the wrong directory

`app/settings.blood:100–121`, `app/context.blood:467–470`, `app/update.blood:3132–3137,3169–3175`

Open the menu for `reports.sql` in window A. In B, switch to a saved-query folder containing a different `reports.sql`. The switch closes file dialogs but leaves A's menu holding a relative name. Choosing Delete in A now fetches the **new** file's stamp, so confirmation passes the stamp check and deletes that file.

**Fix.** Close file and folder menus in every window on a folder switch. Bind relative actions and their replies to the folder generation that created them and reject stale ones.

## 2. Changing page size can redirect Delete to the first row

`app/settings.blood:56–65`, `app/table.blood:282–303`, `grid/state.blood:128–142`, `app/update.blood:1059–1061,1095–1103`

Open a row menu on the fifth row in A. Change rows per page in B, then choose Delete in A while its reload is pending. Restart resets the selection to row zero immediately. The displayed page ID still passes the menu's check, and Delete reads the current selection, staging deletion of the first row. Apply would delete that row. Revert also reads the replacement selection.

**Fix.** Invalidate row menus before rewinding any grid. Capture the selected row identities when opening the menu and reject actions if those identities have changed.

## 3. Redo can replace a new insert with a discarded one

`model/edits.blood:68–80,93–126,267–280`, `app/table.blood:565–585,649–665`

Add a blank row, enter a value, then undo just the value. Choose Discard this new row and add another blank row. The two blank inserts have different IDs, but snapshot matching compares only their cells. Neither intervening operation clears redo. Redo therefore restores the discarded row's ID and value over the new insert, making the old data eligible for Apply.

**Fix.** Clear redo on the first divergent mutation, keeping redo's own history bookkeeping separate. Include insert IDs, origins and row versions in snapshot equality.

## 4. Changing page size drops another window's unfinished edit

`app/update.blood:2246–2251,2263–2269,2281`, `app/settings.blood:56–65`, `app/table.blood:298–303`, `grid/state.blood:128–135`

Type into an inline grid editor in A without pressing Enter. Change rows per page in B. Draft preservation runs only for the initiating window, yet the setting restarts active, populated tables in every connected window. Rewind clears A's editor before its text reaches staged changes, even if loading fails.

**Fix.** Preserve drafts in every affected window before restarting. Defer the restart for any tab whose editor cannot commit its draft.

## 5. Editing a repeated filter changes the wrong OR group

`app/update.blood:1689–1695`, `app/filters.blood:169–179`, `model/browse.blood:70,206–218`, `app/table.blood:859–867`

Build `(A OR B) AND A` with identical A predicates. Edit the last A to C. The editor stores the predicate and replaces the first matching occurrence, producing `(C OR B) AND A`. Once loaded, the unintended expression also drives export.

**Fix.** Track the selected chip by stable ID across displayed and pending filters. Replace only that occurrence, retaining its connector, and cancel the edit if it disappears.

## 6. Referenced by searches for an unapplied parent key

`app/filters.blood:340–365`, `app/table.blood:90–109`

Stage a parent key change from `(7, 12)` to `(7, 13)` and choose Referenced by before Apply. The lookup reads the grid's staged values, so it searches for children of `(7, 13)`. Existing children still reference `(7, 12)`. The result can be empty or belong to another parent.

**Fix.** Read every target component from the same server row in `t.base`, or block navigation while any referenced component has a pending edit.

## 7. Trimming a selected column can silently change the filter target

`app/update.blood:1639–1646`, `app/filters.blood:155–160`, `model/browse.blood:178`

On a table with both `"code "` and `"code"`, select the trailing-space column in the picker and add a filter. The picker preserves the name, but submission trims it before validation. The other column passes validation and is quoted into the SQL, changing which rows appear and export.

**Fix.** Preserve the exact catalog identifier through selection, validation and SQL generation. Limit trimming to the picker search text.

## 8. Palette work grows quadratically with schema count

`app/palette.blood:277–282,319–345,360–375`, `app/update.blood:1961–1966,1982–1987`

Connect to a database with many user schemas and open the command palette with an empty search. Each schema adds a command. Draining both commands and matches with repeated front removals shifts the remaining elements on every iteration, before the 200-item limit applies. After arrow selection, unrelated updates also rebuild the list through `settle_palettes`.

**Fix.** Consume commands in order without front removals and store matches directly in the optional slots used for ranked output. Recompute only when the search or command inputs change.

## Outcome

All eight were real and are fixed. Tests C1 to C7 are in `testkit/review15_tests.blood`, C8 in `perf/budget_tests.blood`; each failed on the reviewed code.

1. Changing the folder closes file and folder menus in every window.
2. Rewinding the rows closes menus about rows, and a menu remembers which rows it was opened for: if others are selected by then, it does nothing and says so.
3. The first change after an undo clears redo, and new rows are compared by their own number.
4. A window with a cell being edited keeps its rows; the new size is taken up when it next goes to its first page.
5. Each filter has a number that stays with it. Change, join and remove go by it.
6. Referenced by reads the key as the database has it.
7. The column's name is taken as it is.
8. The lists are consumed in order. With 10,000 schemas a key takes 11 to 17 ms in a release build; before, nine keys did not finish in 30 s. The list is still rebuilt after each event once the arrows were used, which is now cheap.
