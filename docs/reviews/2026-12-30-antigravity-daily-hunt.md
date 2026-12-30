# Vein Daily-Driver Bug & Usability Hunt (`snap/`)

Walkthrough of a working day using Vein (`snap/`) as a Postico replacement — connecting, browsing schemas, inspecting/filtering/editing tables, writing and running SQL, exporting/importing, and handling errors, disconnects, and sleep/wake.

All 10 findings below are confirmed directly in `snap/` source and exclude gaps already tracked in `snap/docs/ROADMAP.md` (light mode, Structure editing, one table in two tabs, tab dragging, COPY import, SSH port/key fields, boolean/enum cell helpers, lazy cell access, `--script`, `PERF-06`, snapped horizontal column scrolling, and macOS verification items). Ranked worst first.

---

## 1. Crash (out-of-bounds panic) when pressing `cmd-E` with no tabs open

**Type:** Real bug (crash)  
**Where:** `snap/pkg/app/update.blood:2791-2794`, `snap/pkg/app/draw.blood:46, 101-103`

**Trigger:**
1. Open Vein (Connect screen, `w.tabs` is empty) or connect to a database before opening any tab (or close all tabs with `cmd-W`).
2. Press `cmd-E` (`FocusWhere`).

**What happens in the code:**
- `shortcuts()` (`snap/pkg/app/draw.blood:46`) binds `cmd-E` globally whenever `!modal` — which includes both the Connect screen and the empty connected workspace.
- In `act_on()` (`snap/pkg/app/update.blood:2791-2794`):
  ```blood
  .FocusWhere => {
      table_act(mut s.ctx, mut s.windows[i], .FilterMode { sql: true })
      cmds.focus(app.where_field_id(s.windows[i].tabs[s.windows[i].active].id))
  }
  ```
- `table_act()` checks `w.active >= w.tabs.len()` and returns early, but line 2793 unconditionally indexes `s.windows[i].tabs[s.windows[i].active].id` with `tabs.len() == 0` and `active == 0`, panicking out of bounds.
- (Related: on the Connect screen, `shortcuts()` also leaves `cmd-T` active (`draw.blood:29`). Pressing `cmd-T` adds an empty query tab, which flips `in_workspace()` at `draw.blood:90-94` to `true` and immediately boots the user out of the Connect form into a disconnected workspace.)

---

## 2. Sleep/wake, idle disconnects, and SSH tunnels: dead connections go undetected while idle, metadata reconnect hides a dead session, and SSH tunnels hang without keepalives

**Type:** Real bug (connectivity / sleep-wake)  
**Where:** `snap/pkg/runtime/driver.blood:555-570`, `snap/pkg/host/tunnel.blood:52-55`, `snap/pkg/model/profiles.blood:110, 120`, `snap/pkg/host/host.blood:885-896`, `snap/pkg/app/update.blood:1058-1071, 1105-1109`, `snap/pkg/dbx/main.blood:141-159`

**Triggers & what happens in the code:**
1. **Idle connections are never monitored:** `Driver.watched()` (`driver.blood:555-561`) only registers sockets where `l.current.is_some() && l.held.is_none()`, and `Driver.needs_timer()` (`driver.blood:565-570`) returns `false` when idle. If the server restarts, kills an idle backend (`idle_in_transaction_session_timeout`, `idle_session_timeout`, `pg_terminate_backend`), or TCP drops during sleep, Vein never reads the socket while idle — it stays showing `Connected` and continues ticking `IN TRANSACTION <age>` (`state.blood:1158-1161`, `main.blood:144-156`) for an already-aborted transaction.
2. **Metadata reconnect masks a dead session after wake:** If both sockets died during sleep and the user first clicks a schema, searches tables, opens the Connection menu, or types SQL (triggering autocomplete `TypedSchema`/`TypedTables`/`TypedColumns`), `meta` fails with `Event.Lost` first. `database()` (`update.blood:1105-1109`) calls `reconnect_meta()` (`update.blood:1058-1071`), silently reviving the catalog connection while the `session` socket stays dead and any stale `IN TRANSACTION` indicator remains on screen until the user runs something on the session.
3. **SSH tunnels hang silently after sleep/wake or Wi-Fi/VPN switch:** `tunnel_args()` (`host/tunnel.blood:52-55`) launches `ssh` with `-v -N -L 127.0.0.1:$local:$to:$port -o ExitOnForwardFailure=yes -o BatchMode=yes -o ControlPath=none` and **no `ServerAliveInterval` / `ServerAliveCountMax`**. Meanwhile, `Profile.params()` (`model/profiles.blood:110, 120`) connects libpq to `hostaddr=127.0.0.1`, so libpq's `keepalives_idle=30 / keepalives_interval=10 / keepalives_count=4` only probe the local loopback socket to `ssh` (which stays alive), and `tcp_user_timeout=60000` is Linux-only (ignored by libpq on macOS). Because `watch_tunnels()` (`host/host.blood:885-896`) only fires `TunnelLost` when `$prefix.status` is written on `ssh` exit, a half-open tunnel after sleep/wake hangs queries until the OS TCP retransmission timeout or manual Disconnect.

---

## 3. Live SQL autocomplete hijacks `Return` to corrupt aliases/CTEs, suppresses suggestions on every keyword or shorter-name prefix, and breaks after double-quoted qualifiers

**Type:** Real bug (daily SQL editing)  
**Where:** `snap/pkg/app/update.blood:2846-2854`, `snap/pkg/app/complete.blood:26, 29-36, 53-62, 183-188, 220-224, 294-301`

**Triggers & what happens in the code:**
1. **`Return` unconditionally accepts suggestion #0, corrupting table aliases and CTE names:**
   - Type `SELECT * FROM accounts ac` and press `Return` to start a `WHERE` line.
   - `tables_around()` (`complete.blood:159-167`) parses `accounts` as the table and `ac` as its alias (`table == false`). `completions()` offers `public.accounts` because `begins("accounts", "ac")` is true, so `suggestions()` opens the popup with `public.accounts` as item `0` (`cursor == 0`).
   - In `act_on()` (`update.blood:2846-2854`), `.Newline` is treated identically to `.Indent` (`Tab`) whenever `shown_suggestion()` is true — even when the user never pressed `Up`/`Down` to choose an item. Pressing `Return` replaces `ac` with `public.accounts`, turning the query into `SELECT * FROM accounts public.accounts` without inserting a newline. The same happens for any 2+ letter alias (`usr`, `ord`, `inv`, `cust`, `emp`, `prod`) or CTE name that prefixes an existing table, column, or keyword.
2. **Exact-match short-circuit kills all suggestions whenever a prefix matches any keyword or shorter identifier:**
   - `suggestions()` (`complete.blood:295-299`) loops through `found.2` (which always includes `KEYWORDS` from line 26 when unqualified) and executes:
     ```blood
     if name == term || name.ends_with(".$term") { return .None }
     ```
   - Typing `SELECT * FROM or` (for `orders`/`organizations`), `in` (`invoices`/`inventory`/`insert`/`into`), `is` (`is_active`/`issues`), `as` (`assets`), `on` (`onboarding`), `set` (`settings`), `end` (`ended_at`), `min`/`max`/`sum`/`count`, or `SELECT id` when `id` and `id_token` both exist, or `FROM user` when `user` and `users` both exist immediately returns `.None`, suppressing the popup completely at the exact 2–3 character prefix where autocomplete is expected.
3. **Quoted qualifiers (`"MySchema".` / `"order".`) never resolve:**
   - `word_byte()` (`complete.blood:29-31`) excludes `"` (ASCII 34). Both `lookups()` (`complete.blood:183-186`) and `completions()` (`complete.blood:220-224`) compute `start = word_start(text, from - 1)` before `.` and pass `text[start..from - 1]` to `unwritten()`. When the qualifier ends with `"` (including identifiers inserted by Vein's own `written_name()`), `word_start` stops immediately at `"`, producing `qualifier = ""` — so neither catalog lookups nor column/table suggestions work after a quoted schema, table, or alias.

---

## 4. Record sidebar pushes one undo snapshot per keystroke (wiping undo history and cloning the whole page), offers `EMPTY` on non-text types, and drops focus on inline scrollbar drags

**Type:** Real bug (editing / undo / performance)  
**Where:** `snap/pkg/app/draw_table.blood:226-231, 253`, `snap/pkg/app/filters.blood:367-379`, `snap/pkg/app/table.blood:97, 426-434`, `snap/pkg/model/edits.blood:29, 96-99`, `snap/pkg/sqltext/format.blood:96-101`, `snap/pkg/app/cell_editor.blood:116, 279`, `snap/pkg/app/update.blood:3384-3405`

**Triggers & what happens in the code:**
1. **Per-keystroke undo exhaustion & full-page cloning:** Every character typed in a Record sidebar field (`draw_table.blood:253`) fires `.RecordField` → `app.record_field()` (`filters.blood:378`) → `app.stage_cell()` (`table.blood:426-434`), which calls `t.staged.remember()` and `t.refresh()`.
   - Because `UNDO_KEEP` is `100` (`model/edits.blood:29, 96-99`), typing a 100+ character string in one field pushes 100+ snapshots and silently evicts all prior staged edits from the table's undo history. Pressing `cmd-Z` in the grid undoes one character at a time.
   - `t.refresh()` (`table.blood:97`) deep-clones every row of the loaded page (`copy_rows(t.base)`) on every single keystroke.
2. **Bogus `EMPTY` button on non-text PostgreSQL types:** `sqltext.kind_of_oid()` (`sqltext/format.blood:96-101`) only classifies numeric types, `bool`, and `json`/`jsonb`; every other PostgreSQL type (`uuid`, `date`, `timestamp`, `timestamptz`, `interval`, `inet`, `bytea`, enums, arrays) falls through to `.Text`. Both `record_panel()` (`draw_table.blood:226-231`) and `open_cell()` (`cell_editor.blood:116, 279`) check `column_kind(oid) is .Text`, so nullable `uuid`, `timestamptz`, `date`, `inet`, enum, and array columns show an **`EMPTY`** / **`Set to empty text`** button (and multi-line edit icon). Clicking it stages `""`, which fails on Apply with PostgreSQL invalid input syntax errors.
3. **Inline multi-line (`beside`) scrollbar drops focus:** When scrolling a `beside: true` cell editor in the Record sidebar via its vertical or horizontal scrollbar (`update.blood:3384-3405`), `EditorBar` and `EditorSide` call `cmds.focus(app.cell_editor_id())` (the modal dialog ID, which is not mounted) instead of `cmds.focus(app.open_editor_id(s.windows[i]))`.

---

## 5. Staging a new row before a table's first page finishes loading permanently poisons `staged_on = "?"`, blocking Apply until Discard

**Type:** Real bug (data editing / apply failure)  
**Where:** `snap/pkg/app/update.blood:755-761, 789, 1922-1931`, `snap/pkg/app/table.blood:67-70`, `snap/pkg/app/apply.blood:23-30`

**Trigger:**
1. Open a large/slow table (or one whose first page fails, e.g., due to a restored `WHERE` or timeout).
2. As soon as `.Keys` arrives from the fast `meta` connection — while `.Page` is still running on `session` (or after it failed) — click **+ Row** (`InsertRow`) or stage rows via **Import…**.
3. Fill in the new row(s), wait for the page to load, and press `cmd-S` → **Apply changes**.

**What happens in the code:**
- `.Keys` (`update.blood:755-761`) sets `t.meta = .Some(meta)` before `load_page` finishes. `TableTab.editable()` (`table.blood:67-70`) returns `true` as soon as `t.meta` is `.Some`, even though `t.loaded_on` is still `""` (only populated when `.Page` succeeds at `update.blood:789`).
- `stamp_staged()` (`update.blood:1922-1931`) runs at the end of `update()` and latches `staged_on = "?"` whenever `loaded_on.is_empty()`. Because it only writes when `staged_on.is_empty()`, `staged_on` stays `"?"` even after `.Page` arrives and sets `loaded_on = w.server`.
- `start_apply()` (`apply.blood:23-30`) sees `w.server != "?"` and permanently rejects Apply with `"Not applied: whether this is the server these changes were made against could not be checked. Discard them"`, forcing the user to discard their staged rows.

---

## 6. Closing an inactive tab with unsaved work shows the wrong confirmation dialog (inspects `w.tabs[w.active]` instead of the closing tab)

**Type:** Real bug (data-safety UI)  
**Where:** `snap/pkg/app/draw_dialog.blood:141-146`, `snap/pkg/app/draw.blood:410`, `snap/pkg/app/update.blood:167-177, 2531-2534`

**Trigger:**
1. Have a Table tab with staged edits and a Query tab open.
2. Make the Query tab active, then click the `×` button on the **inactive** Table tab (or vice versa: click `×` on an inactive unsaved Query tab while a Table tab is active).

**What happens in the code:**
- Clicking `×` (`draw.blood:410`) sends `.CloseTab { tab: t.id }`, and `request_close_tab()` (`update.blood:167-177`) opens `.DiscardTab { tab: w.tabs[i].id, close: true }` without activating that tab.
- `dialog()` (`draw_dialog.blood:141-146`) ignores the `tab` field (`.DiscardTab { close, .. }`) and checks `w.tabs[w.active].kind is .Query` instead of `w.find_tab(tab)`. Closing an inactive Table tab with staged edits while viewing a Query tab displays **"Close without saving? — What is typed here could not be saved to its file."** (and vice versa), without naming which tab is being closed.

---

## 7. Pressing Backspace once in the Connect screen Password field wipes the entire password (and saving deletes it from the Keychain)

**Type:** Real bug / hazardous daily-use behaviour  
**Where:** `snap/pkg/model/secret.blood:29-33`, `snap/pkg/app/draw_connect.blood:192`, `snap/pkg/app/update.blood:2291-2295`, `snap/pkg/app/conns.blood:128, 152-157`

**Trigger:**
1. Type a password in the Connect form (or load a saved connection whose password came from Keychain) and press `Backspace` once to fix a typo on the last character.

**What happens in the code:**
- Because `ui` lacks a native password field, `draw_connect.blood:192` passes `model.mask(f.password)` (`•••…`) into a regular text field.
- When a single bullet is deleted, `model.unmask()` (`model/secret.blood:29-33`) hits:
  ```blood
  if now.len() < was.len() && !now.any({ c => c != model.BULLET }) { return "" }
  ```
  silently erasing the **entire** password with no UI explanation.
- `FormPassword` (`update.blood:2291-2295`) simultaneously sets `password_typed = true`. If this happened on a loaded saved profile and the user clicks **Save**, `save_profile()` (`conns.blood:128, 152-157`) treats `empty && password_typed && kept_for == account` as an explicit clear and emits `Effect.DeletePassword`, removing the password from the Keychain.

---

## 8. Query errors drop `PG_DIAG_CONTEXT` (PL/pgSQL stack traces), `RAISE NOTICE` is crushed to one 300-char line, and query error messages cannot be expanded or copied

**Type:** Missing / awkward daily-use behaviour (not in `ROADMAP.md`)  
**Where:** `snap/pkg/pq/pq.blood:259-268`, `snap/pkg/app/draw_table.blood:420-439`, `snap/pkg/runtime/driver.blood:533`

**Trigger:**
1. Run a query that triggers a PL/pgSQL function/trigger error, returns a long `DETAIL`/`HINT`, or emits multi-line `RAISE NOTICE` diagnostics (e.g., a `DO` block or migration script).

**What happens in the code:**
- `error_of()` (`pq/pq.blood:259-268`) reads `M` (message), `C` (sqlstate), `P` (position), `D` (detail), and `H` (hint), but **never reads `PG_DIAG_CONTEXT` (`'W'`, 87)** — dropping the PL/pgSQL function name, line number, and call stack that PostgreSQL developers rely on to debug functions and triggers.
- `query_tab()` (`draw_table.blood:420-424`) renders `t.query.message` (`ERROR [code]: msg — detail — Hint: hint`) inside a single clipped `v.text` with no wrap, no click-to-open viewer, and no Copy button. Opening the Statement Log does not recover the full text either, because `finish()` (`runtime/driver.blood:533`) logs only `e.message` (dropping `detail` and `hint`).
- `t.query.notices` (`draw_table.blood:437-439`) is flattened onto a single `26px` bar via `grid.display_text(t.query.notices.trim(), 300)` — any multi-line `RAISE NOTICE` output is truncated at 300 characters with no way to scroll, expand, or copy it.

---

## 9. Shared-session queuing and manual-commit traps: running in Tab 2 behind Tab 1 shows a bogus timer and `Stop` kills Tab 1; plain `EXPLAIN` opens an uncommitted transaction on Production

**Type:** Real bug / awkward daily-use behaviour  
**Where:** `snap/pkg/app/query.blood:55-82, 139-145, 149-179, 214-230`, `snap/pkg/app/update.blood:425-441`, `snap/pkg/runtime/driver.blood:271-294`

**Triggers & what happens in the code:**
1. **Queued Tab 2 looks running and `Stop` cancels Tab 1:** Unlike `start_apply()` (`apply.blood:33`), `run_sql()` (`query.blood:149-179`) does not check `x.session_busy(w.id)`. If Tab 1 has a slow query running on `w.session_key()` and you press `Run` in Tab 2, Tab 2 queues behind Tab 1, immediately sets `running = true`, shows `"Running…"`, and ticks its own elapsed timer (`run_age`) before PostgreSQL has even received it. Pressing **Stop (`⌘.`)** in Tab 2 sends `Command.Cancel` to `w.session_key()` (`update.blood:440`), which calls `cancel_link()` (`driver.blood:271-294`) and **cancels Tab 1's active query** while dropping Tab 2's queued query. (The same happens if you press `cmd-.` while a table page load is silently queued behind Tab 1.)
2. **Spurious `BEGIN` while busy & plain `EXPLAIN` opening transactions on Production:**
   - In manual-commit mode (default for all Production connections), `begin_if_manual()` (`query.blood:139-145`) sends a second `BEGIN` whenever `x.session_busy(w.id)` is true and sets `w.tx = .InTransaction` prematurely (even if the running query is inside a transaction that is about to fail).
   - `outside_transaction()` (`query.blood:55-82`) does not exempt plain `EXPLAIN` (without `ANALYZE`), so clicking **Explain** (`query.blood:214-230`) on a Production connection sends `BEGIN` and leaves an open `IN TRANSACTION` session even though PostgreSQL never executes the query.

---

## 10. Columns, Query History, WHERE History, and `cmd-J` Completion popups ignore mouse-wheel/trackpad scrolling — and sidebar Table Search has no keyboard selection

**Type:** Missing / awkward daily-use behaviour (not in `ROADMAP.md`)  
**Where:** `snap/pkg/app/draw_dialog.blood:192-203, 216-220`, `snap/pkg/app/history.blood:79-86`, `snap/pkg/app/complete.blood:360-377`, `snap/pkg/app/draw_side.blood:339-342`

**Triggers & what happens in the code:**
- Unlike the Command Palette (`draw.blood:288-298`), which has a `scroller_bar` and wheel `on_input` handler, four heavily used list dialogs only slice `first..min(len, first + N)` in a static column with **no `v.scroll`, no scrollbar, and no wheel handler**:
  - **Columns (`cmd-F` on a table)** (`draw_dialog.blood:192-203`): caps at 16 visible rows (`LIST_ROWS`). On any wide table (>16 columns), trackpad/mouse-wheel scrolling does nothing; you can only move past column 16 via keyboard `Down` arrow or typing.
  - **Query history (`cmd-Y`)** (`history.blood:79-86`): caps at 14 visible rows (`HISTORY_SHOWN`) out of up to 2,000 entries, with no wheel scroll or scrollbar.
  - **WHERE history** (`draw_dialog.blood:216-220`): caps at 16 visible rows out of 30, with no wheel scroll or scrollbar.
  - **Catalog completion (`cmd-J`)** (`complete.blood:360-377`): caps at 10 visible rows (`COMPLETIONS_SHOWN`), with no wheel scroll or scrollbar.
- In the sidebar's **Search tables (`cmd-shift-F`)** box (`draw_side.blood:339-342`), only `PageUp`, `PageDown`, and `Escape` are bound — there is no `Up`/`Down`/`Enter` to select and open a matched table without reaching for the mouse (and in **Filter schemas (`cmd-L`)** at lines 347-354, `Up`/`Down` only moves between schemas and cannot step into an expanded schema's tables).

## Outcome

All ten were real and are fixed, but for the parts named here. Tests A1 to A10 are in `testkit/review15_tests.blood`, one of A2 and one of A9 in `runtime/driver_tests.blood`. They failed on the reviewed code, except two that were not run there: the question put to the session (2), and the driver's part of 9, which uses a command that did not exist.

1. `cmd-E` needs a table. On the connect screen only the window's own shortcuts work, so `cmd-T` no longer leaves it.
2. An idle session's socket is watched, without polling. Its end is shown with the server's reason and the transaction it took; nothing is run again. When the catalog's connection went, the session is asked whether it is there. `ssh` gets `ServerAliveInterval` and `ServerAliveCountMax`. Real sleep and wake were not tested: that needs a Mac.
3. Tab takes the lit name; Return only after the arrows. Longer names go on being offered, and quoted qualifiers are read.
4. Typing in one field is one step to undo and redraws one cell. EMPTY is offered for text types only. The bars keep the keyboard in the editor beside.
5. Nothing can be staged before the first rows are read, and the table says so.
6. The question names the tab it is about.
7. Deleting part of the hidden password still clears it, since `ui` does not tell where the caret was, but the form says so and saving leaves the Keychain alone. Emptying the field in one go still removes it.
8. Errors carry their context. **Details** beside the error and on the line of notices opens all of it to read and copy, and the statement log has it too.
9. A statement that waits says Queued and has no timer. Stop acts on the tab in front. The driver leaves out a second BEGIN, and plain EXPLAIN opens no transaction.
10. The four lists scroll with the wheel and a bar. The table search has arrows and Enter. Not done: stepping from **Filter schemas** into an open schema's tables; the table search and `cmd-P` do that.
