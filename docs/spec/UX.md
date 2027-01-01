# UX sketch

Refine as milestones land; screenshots on macOS are the source of truth for look.

```
+--------------------------------------------------------------------------+
| (o o o)  prod-main / app_db  [PROD]          TX: idle   [Commit][Rollbk] |
+------------------+-------------------------------------------------------+
| [filter schemas] | [orders x] [scratch-3.sql x] [+]                      |
| * public         | WHERE [ status = 'open'                       ] [Run] |
| > billing        | id     | customer_id | status | total   | created_at  |
| v tenant_001     |  ...virtualized grid...                               |
|     orders       |                                                       |
| > tenant_002     | 300 rows  < prev  next >   2 staged  [Preview][Apply] |
|------------------+-------------------------------------------------------|
| Scratch files    | Log panel (toggle)                                    |
+------------------+-------------------------------------------------------+
```

Launcher window: connection list with folders and search (Postico-style).

Keys: cmd-N new window, cmd-T new scratch tab, cmd-W close (window: fixed by the
native Window menu; tab-close binding TBD in M0), cmd-P palette (tables, schemas,
scratch files, every command), cmd-Enter run (cmd-shift-Enter all), cmd-. cancel,
cmd-S apply/save, cmd-Z undo, cmd-R refresh, cmd-O open a .sql file,
cmd-L filter schemas, cmd-shift-L log, cmd-shift-F search tables,
cmd-F columns (find in the editor, filter in a result), cmd-E WHERE, cmd-K filter by cell (cmd-shift-K exclude),
cmd-B follow foreign key, cmd-U preview its row, cmd-shift-B referenced by, cmd-shift-Z redo, cmd-, settings, cmd-plus / cmd-minus / cmd-0 text size, cmd-I record sidebar, cmd-shift-C copy special,
cmd-shift-[ and ] previous/next tab, cmd-1 to cmd-9 a tab by number (9 is the last),
cmd-/ comment lines, cmd-V one value into a cell.

In the editor the statement that Run would send stands on a faint block: whole lines, but only
its own characters where a line holds something else too. Nothing to run, no block. A selection is
what Run sends and has the accent's colour; the statement it begins in keeps the block. The caret's
line is marked in the gutter only. The log's upper edge drags like the split; a double-click puts
either back.

The inline list of names takes up, down, Tab and Escape only while it is on screen, and Return only after up or down; its foot says so.
A foreign key's cell ends in an arrow in the accent's colour, and a NULL has none. With several keys the choice opens as a
menu at the arrow. Its editor has a list of rows hanging from the cell, name at the left and key at the right, which never takes the keyboard.
A dragged query or folder follows the pointer by name; the folder it would go to is lit, or a **Top level** row at the end of the list. cmd-[ and cmd-] go back and forward through the tabs that were in front, each with its filters and cursor. A selection count appears in the status bar from two rows on.

Filter chips: a press on a chip edits it, its ✕ removes it. Between two chips stands `and` or `or`; a press turns it over. Chips
joined with `or` stand in brackets, as they do in the SQL.

A text of several lines opens in the record sidebar where its field was. Going elsewhere stages it, Escape asks once. When its row
is no longer the one shown, the same editor stands in a dialog: text being typed is never out of sight.

Over a table the record sidebar has a switch, **Selected row | Referenced row**. The second follows the selected cell and is only read; a cell that
references nothing leaves it empty but for the reason.

A cell with a few possible values (boolean, enum, date or time) opens a menu under it on Return or a double-click, the present value ticked,
with "Type a value…" last. Typing a letter still types. In the record sidebar a boolean and a time have pills, an enum a button with the same menu.

Whoever waits for a lock is told: over the table's grid, or in a band under the tabs for a statement, with who holds it and
"Stop waiting" beside it. The band is on every tab, since the session is one.

An import that goes straight into the table keeps its dialog: how far it is, and Stop. Escape stops too. An error stays in the dialog.

Right-click menus open at the pointer, one pixel off it, and move in from the window's edges; a
submenu opens beside its entry, or on the other side when there is no room. Order: open, copy, add,
look after, then rename and what destroys, last and in red. An entry that asks something first ends
in "…". Return on a drop or truncate question does nothing by itself: the button must be reached.

In the schema filter: up/down choose, through the tables of open schemas too; Enter expands a schema and opens a table, cmd-Enter pins, cmd-Backspace
hides. The filter takes words (any may match), `*` globs and `-word` exclusions.

Dialogs stand in the middle of the window. One taller than the window scrolls, with its buttons in reach. The palette stands near the
top, the list of columns under its button. A notice about a refused action stands at the foot of the page, does not take the keyboard,
and goes when the page is reloaded or the reason is gone.

The pager says `Rows 1–300 of ~12,400`, in the toolbar and in the status bar; `~` is an estimate. When more follow, "Next page" is an
outlined button and a line after the last row says so. A path field has its Browse icon inside, at the left.

Hovering a schema or a table shows its refresh icon at the right. Only the control that is pressed or focused is outlined, not what stands on it.

The wording of everything on screen follows "UI text" in CLAUDE.md. No "·" between things.

The native menu bar has File, Query and Help through a patch over the toolkit (vendor/README.md); other commands live in the palette,
shortcuts and in-window menus.

A tab follows the pointer's place in the row once it has been pulled a few points; less is a click. The others make room at once,
and letting go is all there is to it. The ✕ and the right button still do what they say.

In Structure a line that can be changed shows a pencil while the pointer is on it. It opens the menu that a right-click opens.
"+" stands beside the headings COLUMNS and INDEXES. Every entry leads to the dialog with the exact SQL.

Text that is only read (errors, dialog SQL, query plans, the dump command) is selected by dragging; a double click takes a word, cmd-A all of it, cmd-C copies.
