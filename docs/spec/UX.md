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
cmd-F columns, cmd-E WHERE, cmd-K filter by cell (cmd-shift-K exclude),
cmd-B follow foreign key, cmd-I record sidebar, cmd-shift-C copy special,
cmd-shift-[ and ] previous/next tab.

In the editor the statement that Run would send stands on a faint block: whole lines, but only
its own characters where a line holds something else too. Nothing to run, no block. A selection is
what Run sends and has the accent's colour; the statement it begins in keeps the block. The caret's
line is marked in the gutter only. The log's upper edge drags like the split; a double-click puts
either back.

Right-click menus open at the pointer, one pixel off it, and move in from the window's edges; a
submenu opens beside its entry, or on the other side when there is no room. Order: open, copy, add,
look after, then rename and what destroys, last and in red. An entry that asks something first ends
in "…". Return on a drop or truncate question does nothing by itself: the button must be reached.

In the schema filter: up/down choose, Enter expands, cmd-Enter pins, cmd-Backspace
hides. The filter takes words (any may match), `*` globs and `-word` exclusions.

Platform limits that shape the design (see ../BLOOD-NOTES.md): the native menu bar
cannot be extended, so commands live in the palette, shortcuts and in-window menus.
