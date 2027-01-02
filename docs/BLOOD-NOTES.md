# Blood: what we learned (verified on 0.0.26 unless noted)

Read first: `~/.blood/default/share/skill/SKILL.md`, `blood guide <topic>`.
Package sources with examples: `.local/blood-src/` (shallow clone of tag v0.0.26).

## Language / toolchain
- Closures must spell parameter modes: `{ move t => .. }`, `{ s, mut v => .. }`. Compiler hints are exact.
- `for line in std.text.split(doc.text(), ..)` can trip `view_escapes`; take `to_str()` first.
- `blood test` in debug is fast (about 1-4 s per POC package). Release: `--release`.
- After changing deps delete/regenerate the lock: `blood pkg lock`.

- `@std.Json(omit_empty)` is refused on `bool`; use `Option<bool> = .None`.

## FFI
- `extern service X { fn f(..) = "c_symbol" }`, symbols allow-listed in `ffi.symbols`.
- `c_flags`/`lib_dirs` may not point outside the package. `-I/usr/include/...` is allowed,
  `-I/opt/homebrew/...` is NOT. `ld_flags: ["-L/opt/homebrew/lib"]` is allowed.

## ui
- Custom drawn (Metal + CoreText on macOS), not AppKit widgets.
- `v.on_input` / `v.on_click` attach AFTER a container closes; calling on_input first inside it is a silent no-op.
- `v.scroll` scrolls vertically only. Horizontal wheel deltas reach `on_input`. No translate style.
- `v.field`/`ui.TextField` are single-line (newlines become spaces). `v.editor` renders a
  `SharedDocument` but the app must apply edits. `platform_field` has no macOS backend (by source reading).
- Native menu bar is fixed (App, Edit, View, Window); `ui.Menu` is not wired to it (by source reading).
- `step_with` may reuse a staged frame: `w.invalidate()` after out-of-band state changes.
- `ui.app.Runner`: multi-window; `shell.fd` uses a GCD source on macOS. `open_headless`
  still needs the Linux window headers.
- `ui.desktop`: file dialogs and Keychain (`CredentialHost`), macOS; unsupported on Linux.
  Clipboard text: `ui.Window.clipboard_read/write` (needs WindowHost).
- macOS build needs Xcode CLT 16.3+. Linux rendering needs Clang 19 (`#embed`) + wgpu-native v29;
  tests need neither. `scripts/screenshot.sh` sets both up privately and renders to PNG.
- `--headless-render <png> --frames N` is read by the native shell from the process command line.
- External packages may only include headers from their own root or system roots, even with
  `-isystem`. With `BLOOD_CC=PREFIX/bin/x`, `PREFIX/include` and `PREFIX/lib/clang` count as
  system roots; that is how headers under `.local/` are accepted (symlinks are resolved first).
- A `BLOOD_CC` wrapper must have a name ending in `clang` and pass `-v` probes through unchanged.

## Upstream
Pre-alpha, no back-compat before 1.0, outside PRs not accepted. Pin the toolchain;
treat upgrades as their own task with a full `scripts/check.sh`.
- `$$` inside a normal string is one `$`; `"$fn"` is a syntax error. Use `r"..."` for dollar-quoted SQL.
- `try f()` is refused when `f` has two failure types; write `let x: Option<T> = try f()`.
- `std.json.Cursor` child offsets are not document offsets; track positions yourself.
- `for x in std.text.split(s[a..], ..)` escapes a view; bind an owned `.clone()` first.
- Never call `PQconnectPoll` before the socket is ready: it blocks in `recv`.
- Join strings with `std.text.join(vec, sep)`; `Vec` has no `.join`.
- `?` between creating a linear value (e.g. `TempDir`) and consuming it is refused; `defer` the close.
- `copy`, `clone`, `to_owned` are reserved method names; use `duplicate`.
- `blood test -k TEXT` runs tests whose name contains TEXT.
- A closure parameter taken by mutation is `{ mut d => .. }`; `move mut d` does not parse.
- After `let .Variant { .. } = move x else { .. }`, `x` is moved even on the else path;
  copy the fields out with a borrowing `match` instead.
- There is no `r"""`; in ordinary and `"""` strings `$$` is one `$`, so SQL `$$` is `$$$$`.
- A function cannot `provide` a default layer such as `std.sys.SystemProcess` itself: the
  service goes in `needs` all the way up, or is provided at `main`/`test`.
- A focused `ui` field claims editing keys (and Up/Down on macOS only) before `View.key`;
  bind them with `v.on_key` right after the field. Enter and Escape fall through.
- Child processes: `std.sys.IoChild` is linear, awkward to keep in a struct. `pkg/host`
  runs tools through `/bin/sh` in the background and polls an exit-status file.

## Gotchas found 2026-12-29 (spec-gap work)

- A `priv` field seals a struct literal outside its package, even when every other field is `pub`.
- Returning `rows[0][0] ?? x` or a slice (`word[1..n]`, or `.replace` on one) borrows the local and is refused (`view_escapes`); bind to a `let v: str = slice.clone()` first.
- `for x in vec { other.push(move x) }` only moves the borrow; drain with `while !v.is_empty() { let .Ok(x) = try v.remove(0) else { break } ... }`.
- `str.lines()` has no `.enumerate()`; use `std.text.split` and index.
- A declaration that is `priv` cannot be named with its qualified name from another file of the same namespace.
- In a `"..."` string (also `"""`), `$` must be written `$$`.
- `ui.View.stack` lays children over each other: use it for palettes and popups. It takes part in node ids.
- With `client_encoding=UTF8` a SQL_ASCII server refuses the whole read on one bad byte; the driver switches such connections to SQL_ASCII and the app blocks writing those values.
- libpq through a tunnel: keep `host` (TLS name), set `hostaddr=127.0.0.1` and the local port; pg_dump and friends need `PGHOSTADDR`.
- The tests share one server with 100 connections; a rare "no connection to the server" in `testkit.exec` passed on rerun.
- `try x catch {..}` is not an `Option`; in a helper that cannot use `?`, pass the value in from the test body.
- `ssh -v` through `ProxyJump` prints "Entering interactive session" from the inner `ssh -W` first; wait for "Local forwarding listening on 127.0.0.1 port N." instead.
- Tests expect the TLS server and sshd as well: `scripts/pg-test.sh start-tls` and `scripts/ssh-test.sh start` (check.sh runs both).
- `ffi` `ld_flags` refuses linker options such as `-Wl,-headerpad_max_install_names` (0.0.26): only paths inside the package and language, macro, warning, optimisation or system-dir flags.
- A test that must miss a deadline or a wake-up has to imitate the loop (`event_loop` in runtime/driver_tests): `run_until_idle` ticks regardless and hides a stall.
- `Runner.send` drops a message for a window that is not open yet; `dbx.deliver` gives it to the app instead.
- `ui.doc` keeps a limited undo history: `apply(.Undo)` may give `None` before the app's own list is empty.
- `write` of a new file follows the umask; pass a mode to `open_mode_os(.., CreateNew, mode)` for anything private.
- A text node (`text`, `text_box`, `spacer_styled`) paints no `bg` and no border from its style. Fill with `v.rect`, a styled row around it, or `paint_rect` on its container, which must come before the container's first child. The grid's selection and staged colours were invisible for this reason until a test counted `t.w.slab.v.decl.paints`.
- `opacity: 0.0` takes a node out of clicks and Tab; `look.reveal` uses 0.0005.
- A list hanging from a control is clipped by any ancestor with `clip_children`.
- `ui.Font` has no italic. `text_box` does not centre a smaller font vertically: pad the top.
- An `if`/`match` with float literals inside arithmetic or a tuple needs its type written.
- `priv` names are unique per package, not per file.
- Sums of `f32` widths in a different order differ in the last digits: compare edges with half a point of slack.
- A headless render ends by closing its window; an app that asks "lose this work?" then never ends (`main` answers it when `VEIN_SHOW` is set).
- The scene's `.Down`/`.Up` inputs carry no modifiers. Test cmd- or shift-click with `route_event_with` (`click_mods` in `grid_tests`), or send the grid its `.Pointer` message.
- psql (16.16) stops reading, exit 0, at a lone `;` straight after COPY data. Nothing fed to it may count on being reached.
- A click on a node that handles `.Down` takes the keyboard from a focused field. After a press on a list's own bar, `cmds.focus` the field again.
- `v.text` with a hugging height can cut the underscore off 12 pt mono text at some offsets: give it a `text_box` of the row's height.
- A `v.scroll` with `align: .Center` does not centre its child: wrap it in a row with `justify: .Center`.
- An overlay rect with `blocks_input: false` and an `on_click`, declared before the page, is above the page and below popups declared later.
- A `v.field` keeps caret and undo by its `ui.Id` for as long as it is drawn, and resets them only when the drawn value differs. A field that comes to stand for something else (another row, tab, connection) with an equal value takes the old undo along: put the identity in its key.
- An unannotated `[...]` literal is a fixed-size array without `.contains`: write `let xs: Vec<str> = [...]`.
- A `catch` arm names the error type in full: `ui.desktop.Error.Unsupported => …`.
- `ui.dispatch_with(scene, state, msg, draw, on)` delivers a message to a `Scene` with its `cmds`, as `Runner.send` does. The test harness uses it for
  messages to the window on screen, so focus that comes with an answer is seen in tests; those to other windows only update the app.
- `v.measure_text` needs `mut v`, so a helper that measures takes `mut v: ui.View<Msg>`.
- `/bin/sh` gives a program started with `&` an empty stdin and an ignored SIGINT. Pass stdin on as `{ cmd <&3 3<&- & } 3<&0`; psql, pg_dump and pg_restore set their own SIGINT handler.
- Tests run in parallel against one server: never connect to `template1`, and never run two suites at once (database names are fixed).
- A faint alpha paints stronger than its number (probably blended in linear light): white at 4 % on near-black shows as a clear grey. Use opaque theme colours for faint grounds, and look at a screenshot.
- In a headless scene two clicks at one place are a double click, however much happened between them: after `edit_cell`, click another cell first.
- `kill`-style timing tests: set `t.hold = true`, or `pump` settles and never calls `Host.tick`, which is what notices ended programs and tunnels.
- A press handled in `on_input` with `.Send` wins over the same node's `on_click`. Presses of other buttons never click: they reach the nearest node whose input mask has `.Down`.
- ctrl-click on macOS arrives as the LEFT button with `mods.ctrl`. Elsewhere Ctrl arrives as `cmd`.
- `Scene` test inputs carry no button or modifiers: go through `ui.Window.headless` and `route_event_with` (`Harness.press_with`).
- A closure that captures cannot be kept in a `let`: make it a method on a small `@derive(Copy)` struct.
- `cmds` go to the window a message is delivered to. An answer sent to window 0 sets focus in whichever is first, so `host` addresses it by its connection.
- Postgres: `LOCK TABLE` refuses materialized views and foreign tables, and on a view locks the tables under it. `ALTER … OWNER TO` the present owner takes the lock and changes nothing.
- Postgres: a simple-protocol message of several statements is one transaction, so `set_config(…, true)` at its start holds for the rest and is gone after it, on an error too.
- Postgres: a `DO` block reads tables, the catalog too, by the transaction's snapshot, but `to_regclass` and DDL go by the present. In REPEATABLE READ the two disagree.
- Postgres: an event trigger on `ddl_command_start` can stand in for another session that acts in the middle of a block (`review13_tests`, G3).
- A `Map` is walked with `.entries()`; fixed arrays (`[u64; 4]`) have no `.contains`.
- `x.f(x.g)` on two fields of a long indexed path (`s.windows[i].tabs[t].grid.set(s.windows[i].tabs[t].table.data)`) can be refused as a live view: pass the element to a small `mut t` function.
- A field's placeholder is not in what `Harness.shows` reads: assert the value.
- Postgres: `pg_get_indexdef`, `pg_get_triggerdef`, `pg_get_expr` and the size functions wait for an ACCESS EXCLUSIVE lock on the table.
- Postgres: a cancel can land between two inner blocks of a PL/pgSQL loop, where the inner handler does not catch it: a test that must survive every cancel nests its handler.
- `for x in std.mem.replace(mut v, [])` only borrows the elements. To move them out: `let q = std.mem.replace(mut v, [])`, then `for x in move q`. Draining with `remove(0)` moves everything after it each time: 10,000 schemas in the palette took seconds.
- `sh.fd` on an idle socket costs nothing until it is readable. What makes it readable must then be read (`PQconsumeInput`, notifications too), or the loop spins.
- libpq: a socket that turns readable while nothing runs is a notice, a NOTIFY or the end. The server's last words arrive as a notice before `PQstatus` turns bad.
- `kind_of_oid` calls every type text that is copied as text (uuid, dates, enums). Ask `app.holds_text` whether a column can hold empty text.
- An `if … { x } else { .None }` in a `let` needs a type annotation, and so does a `let at = 1` that only meets lengths: `let at: u64 = 1`. Lists in a `for` too: `[1u64, 2]`.
- A `catch` arm for a struct error destructures it: `catch { CsvError { line, fault } => …}`, not `e: CsvError`.
- libpq: during COPY FROM STDIN an error of the server's is not reported before `PQputCopyEnd`. `shim.c` takes input that is no notice for the answer. Do not call `PQconsumeInput` elsewhere while feeding, or it is missed.
- Postgres: with a table under ACCESS EXCLUSIVE, `format_type`, `pg_get_constraintdef` (tried on 16) and `pg_locks` answer; `pg_get_expr` waits.
- Tab in the harness does not reach controls below the visible part of a scrolling form.
- `std.os.Fd` is linear. To keep one in a plain struct, hold `std.os.into_raw(move fd)` (an `i32`) and wrap it with `std.os.from_raw` for each use, taking it out again.
- Postgres: several statements in one simple message may include `LOCK TABLE` and a `COPY … FROM STDIN`; they are one transaction, and a failure of the last undoes the COPY.
- Postgres: `pg_identify_object_as_address` reads a column's present name even under an old snapshot; `pg_attribute` does not.
- Replacing a file by rename, or any change of its attributes, moves the ctime of the old inode, which an open descriptor sees.
- A node has one pointer handler: a second `on_input` or `on_context` on it is shadowed without a word. Handle both buttons in one.
- A press that a parent's `on_input` answers with `.Send` does not reach a child's `on_click`. Let it `.Pass` over the child's place (see `tab_input`).
- The ink of a text field whose style has no `color` comes from the toolkit's theme: a light window needs `theme: .Light` in its `WindowSpec` too. `ui` cannot tell what the system's appearance is.
- Tuples of literals in a `for` list are untyped; a small function per element is simpler.
- Postgres: `EXECUTE` in PL/pgSQL runs several statements from one string, though the protocol takes one. With `standard_conforming_strings` off a backslash escapes in `'...'` too.
- Postgres: `'...'` after a line break continues the string before it, by the rules of the first: `E'a'` and then `'\''` on the next line are one.
- Postgres: `format_type`, `pg_get_expr` and `regclass` leave out the schema when it is in the search path. Set it empty in the transaction to get names that mean the same anywhere.
- Postgres: `ALTER INDEX x RENAME` also renames a table called x.
- Postgres: names of `pg_catalog` are written without it even under an empty search path. A session whose path puts another schema before `pg_catalog` reads them differently.
- Postgres: TRUNCATE CASCADE climbs from a partition's foreign key to the partitioned table (`conparentid`) and empties what refers to that. `LOCK TABLE` takes heirs along, `CREATE INDEX` does not.
- Postgres: the right to call a function is checked when the statement starts, so `case when has_function_privilege(…)` does not spare one that is denied. Send it as a statement of its own, last.
- A list opened from inside a dialog is cut off by the dialog's clip: draw it from `sheet`, over the dialog, at the press's coordinates.
- `grid.draw` takes Tab for its cells: a grid inside a form sets `Data.tab_leaves`.
- On macOS run the tests with `PG_BIN` and `PATH` pointing at `postgresql@16/bin`.
- An overlay whose container has `blocks_input: true` is a modal backdrop: everything under it loses the keyboard. Leave it out for notices.
- Two clicks at one place within 400 ms are a double click, in tests too.
- `StrokeStyle` has butt caps by default, which draw nothing for a line of no length: the dots of Lucide icons need `ui.CAP_ROUND`.
- Default arguments cannot be left out where a function is passed on as a value or called from another package; write a second function.
- After a change in `vendor/` or of a `package.blood`: `rm package.lock && blood pkg lock`.
- `perform` runs on the main thread. Anything in it that waits for the user (a modal panel) stops the window.

- testkit: `t.hold` is not a freeze. A test that needs the database not to have answered sets `t.unheard`; with `hold` it passes or fails by how fast the server is.
- `initdb` takes its encoding from the locale: without a UTF-8 one the cluster is SQL_ASCII and the encoding tests fail. `pg-test.sh` names UTF8.
- testkit: sending a statement also takes in what the server has answered (`Driver.execute` ticks). `t.unheard` keeps those answers until it is off again.
- A test that cancels a statement has to make it slow (a trigger with `pg_sleep`): a local server may be done first.
- testkit: a list another test can change (the server's databases) must not be read again between choosing an entry and clicking it: set `t.unheard` around the two.
- OpenSSL 1.1's `req -x509 -addext` adds to the extensions of the system's config, and a certificate with one of them twice is invalid. Use `-config`.
- The toolkit has no selectable static text. Use `app.selectable_line` or `app.selectable_rows`.
- A `Vec<T>` passed to a function that only reads it takes no `move`; an array literal has no `.view_of`.
- libpq: on a non-blocking connection `PQputCopyData` takes every piece and lets the output buffer grow (to 2 GiB); it says 0 only when it cannot grow. Ask `PQflush` first and hand nothing over while it returns 1.
- `std.sys.Fs.stat` does not follow a symbolic link (`st.kind is .Symlink`): go through `follow` in `pkg/host` before asking whether something is a file or a folder.
- A simple-protocol message with no statement in it (a comment, a lone `;`) answers `PGRES_EMPTY_QUERY` (0), which has no error fields.
- Postgres: `order by "id"` means an output column of that name before the table's: with `select "id"::text` the rows sort as text. Qualify it (`r."id"`).
- `blood test` in two copies of the tree at once: the second waits for the first.
- Postgres: an unqualified operator is resolved by exact argument types across the whole search path first: `name !~ 'x'`, `oid = 0`, `oid = to_regclass(..)`, `varchar = $1`. Cast to a pair pg_catalog has, or write `operator(pg_catalog.=)`.
- `blood test` runs tests that reach C code one after another, a process each, whatever `BLOOD_JOBS` says. Runs in different
  `--slot NAME`s go at once; each slot is a store of its own (about 250 MB in `~/.cache/blood`), slow the first time.
- A debug build copies a constant array each time it is named: `TABLE[i]` in a loop copies all of it per index.
  Bind it with `let` first. `theme.icon` alone was most of the processor time of the UI tests.
- testkit: with `hold` off, every event waits up to 20 s for a running statement. Press Stop while `hold` is still set.
- `cli` ships with the toolchain: use it without a `Dep` (`blood pkg add cli` is refused).
- A layer's `let` step takes one direct call without type arguments: put `Shared.new_mutex<T>(…)` in a helper function.
