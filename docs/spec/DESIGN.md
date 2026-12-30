# Design (v1)

Merged from two independent proposals (Codex, Antigravity) and the owner's first Mac session.
Rule: **the data is the brightest, clearest thing in the window.** Quiet chrome, one crimson accent.
Where the `ui` toolkit cannot do something here, note it and do the closest honest thing.

## Window
```
| ● ● ●   connection / database  [env]                               [cmd-P]  [+ Query] |  title 38
| [Database | Queries]   | ▦ t01 •  ▦ t02  SQL report.sql  +                            |  tabs 34
| search                 | [Data|Structure]  Filter  + Row   ⟳  Columns  •••           |  toolbar 40
| PINNED                 | # | id ↑ | name            |   amount | created_at          |  header 30
|  v tenant_001          | 1 |    1 | row 1           |     1.50 | 2026-12-29 …        |  rows 27
| SCHEMAS            ... | ...                                                          |
|  > public              | ● 2 changes: 1 edited, 1 new          Discard  [Review ⌘S]  |  pending 44, only when staged
| connected              | ‹ 1–300 ›  Count        Auto commit ⇅   Idle   Log          |  status 30
```
- The first 80 px of the title row belong to the traffic lights. Nothing else goes there.
- Initial window 1280 × 820. Sidebar 244, resizable if cheap. 4 px spacing grid, 6 px radius.
- Production: an outlined PRODUCTION badge and a thin crimson/amber rule, not a painted-over screen.

## Colour tokens
Two sets with the same names, `theme.DARK` and `theme.LIGHT`. Dark:
window `#0C0C0C` · canvas `#101012` · sidebar `#161618` · chrome `#1A1A1D` · raised `#212125` ·
field `#111113` · hover `#29292E` · selection `#33333B` · separator `#303034` · gridRule `#242428` ·
headerRule `#45454C` · text `#F4EEEE` · secondary `#C3BFC4` · muted `#A4A1A8` · disabled `#77747C` ·
accent `#E01E3C` · accentHover `#EC2947` · accentPressed `#BD1631` · accentText `#FF788B` ·
accentSurface `#30171D` · warning `#E4B878` · success `#91C8AC`.
Syntax: keywords `#EFA2AF`, strings `#B5C9AF`, numbers `#DCC39F`, comments `#96939D`. No blue anywhere.

Light, warm paper with the same crimson:
window `#E9E5E3` · canvas `#FDFCFB` · sidebar `#F3F0EE` · chrome `#EFEBE9` · raised `#F6F3F1` · field `#FFFFFF` · hover `#E7E1DF` · selection `#DBD3D1` · separator `#D8D1CE` · gridRule `#EBE6E3` · headerRule `#B8AFAC` · text `#1F1A1B` · secondary `#4A4345` · muted `#645B5E` · disabled `#7A7074` · accent `#C8183A` · accentHover `#D92345` · accentPressed `#A51230` · accentText `#B01530` · accentSurface `#FBE6E9` · warning `#80520A` · success `#1F6843`.
Syntax: keywords `#A61C3C`, strings `#3A6631`, numbers `#84500F`, comments `#6D6564`.
In both, text has a contrast of 7 on every ground, secondary 4.5, and muted, accent, warning and success 4.5 on the plain ones (tested).

All colours and sizes live in ONE theme module used by app, grid and editor. What draws takes a `theme.Colors` and names no colour of its own.

## Type
Inter for chrome (13 px; headings 22; section labels 11 semibold), JetBrains Mono for grid (13) and
editor (14, line 21). Both SIL OFL, bundled with their licences, if the toolkit can load fonts;
otherwise the best system faces at these sizes. No ligatures in grid/editor.

## Icons
Real vector icons (Lucide set, ISC, keep the notice): database, layers (schema), table-2, eye (view),
file-code (SQL), folder, chevrons, pin, eye-off, key (primary key), list-filter, columns-3, ellipsis,
play, square. Never text glyphs standing in for icons.

## Toolbar and footer
Table toolbar holds only: Data/Structure, Filter, + Row, Refresh, Columns, ••• (Import, Export,
Duplicate, Delete, Set NULL, record sidebar). Paging and Count go to the status bar. Apply/Discard
exist only in the pending bar. Disconnect/edit connection live in the title bar's connection menu.
Ordinary buttons are transparent until hovered; filled crimson only for the primary action.

## Filters
`Filter` opens a row under the toolbar: column dropdown (all columns, hidden too, with type),
operator dropdown, value, Add; `SQL` switches to the WHERE box with history. Active filters are
chips: press one to edit it, its ✕ to remove it, the word between two to join them with `or` or `and`. The word "Apply" is only used for database changes.

## Grid
Raised header with a bottom rule and vertical separators; faint column and row rules. Drag a header
edge to resize (8 px hit area, resize cursor, double-click fits). Numbers right-aligned. Key icon on
primary key columns. NULL muted italic.
Selection: click selects the row and focuses the cell; shift extends, cmd toggles.
| Keys | Action |
|---|---|
| double-click / Return | edit cell; Tab moves on; Esc cancels |
| cmd-Backspace (also Delete) | stage delete of rows selected as rows; a block of cells is refused, and so is a held key |
| shift-Space | select the rows of the selected cells |
| cmd-C | copy selected rows (TSV on the clipboard) |
| cmd-V | stage copies as new rows, scroll to them, select them, mark NEW |
| cmd-Z | undo the last staged change |
| cmd-S | review and apply |
Set NULL in the cell editor is a labelled `NULL` button with a tooltip, disabled if not nullable.
No other shortcut sets NULL by accident.

## Sidebar
Segmented `Database | Queries`. One search field. Pinned schemas in their own section, shown once.
Pin/Hide on hover and in the right-click menu, not permanent glyphs; hidden count and Restore in the section
menu. Scrolling: fractional pixel offsets, no thresholds, clamped on every change, same direction as
the grid and following the macOS setting, a draggable scrollbar.
**Queries** is the library: folders and `.sql` files, scratch below, rename/move/delete by menu.

## Query view
Run (selection or statement; menu has Run all), Stop with elapsed time while running, Format,
Explain. Editor fills the tab until there are results, then a draggable split. Export sits on the
results header. The statement Run would send stands on `statement` (`#2B2B35`, light `#F4EAEA`), a selection on the accent at 42 %.

## Connect screen
Saved connections grouped on the left; on the right a form with a permanent label above every field,
SSL / SSH / Advanced collapsed, Test connection, Save, Connect. Environment is a dropdown.

## Lists, sheets and bars
- Right-click menus: 236 px (submenu 212), rows of the sidebar's height, icon, label, shortcut or arrow at the right,
  the popup's ground and edge. The lit entry has the selection's ground; a red one the accent's faint ground. The
  sidebar row a menu belongs to stays lit. Nothing behind the menu dims.
- A press outside a menu, dropdown, the Columns list or the palette closes it and does nothing else. Sheets that ask
  something close only by their buttons or Escape.
- Menus hang 4 px under what opened them. Columns is such a list, not a sheet: the table it changes stays in view.
- SQL about to run is wrapped and coloured, never cut at the side. Values and program output scroll both ways instead.
- A scrollbar stands on the colour of what it scrolls. The editor has a vertical one only.
- Tick boxes mean on or off; a type or a hint beside a name is 11 px and disabled ink.

## macOS
Repaint while resizing. About Vein (mark, version, licences, website). App icon and a `.app` bundle
script. Menus as far as the toolkit allows: About, Settings, New Window, Open SQL File, Close Tab,
standard editing, View toggles. Everything else stays in cmd-P.
