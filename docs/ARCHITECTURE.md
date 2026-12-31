# Architecture

## Shape
```
 macOS events ──► ui (Blood pkg) ──► update(state, msg) ──► state + Effects (data)
                        ▲                                        │
                     draw(state)                                 ▼
                        │                               runtime: executes effects
                        └──────────── Msg ◄──────────  (libpq sockets, files,
                                                        keychain, clipboard, ssh)
```
`update` and `draw` are pure. All I/O is an `Effect` value executed by a driver.
Tests run the same `update`/`draw` with a test driver: no window needed.

## Packages (Blood workspace, `pkg/*`)
| Package | Contents |
|---|---|
| `dbcore` | shared data types: results, errors, commands, events, log entries. No I/O |
| `sqltext` | quoting, tokenizer, statement splitting, hazard detection, copy formats, CSV/JSON parsing, URLs |
| `model` | catalog and page SQL, staged edits, apply SQL, connection profiles |
| `pq` | C shim over libpq and the Blood wrapper |
| `runtime` | the driver: connections, job queues, statement log, password redaction |
| `editor`, `grid` | the two custom widgets |
| `app` | state, `update`, `draw`. Pure; asks for I/O with `app.Effect` |
| `host` | executes effects: database, files, scratch folder, export; writes `app.log` |
| `dbx` | `main`: windows, Keychain, clipboard, timers, fd watches. Not covered by tests |
| `native` | C and Objective-C for `dbx`: the file panels, and the watcher that logs a main thread that stopped |
| `testkit` | headless harness driving the real app through UI events against real Postgres |
| `perf` | the PERF budget tests |

## Database access: libpq through FFI (not Blood's `pkg/pg`)
Single-threaded and non-blocking: `PQconnectStart`/`PQsendQuery`, then the socket fd is
declared with `shell.fd(..)` so the UI loop wakes when data arrives. No worker threads.
- One **session** connection per window (user statements, transactions).
- One **metadata** connection per window (catalog, search, cancel-safe), so an open or
  failed user transaction never blocks the sidebar.
- A connection runs one query at a time; runtime queues per connection.
- Results stay in the `PGresult`; only visible cells are copied into Blood (still to be done: rows are currently copied out whole).

## Catalog queries
Schemas: `pg_namespace` only. Relations: `pg_class where relnamespace = $oid`.
Columns: `pg_attribute` by table oid. Search: `pg_class join pg_namespace where relname ilike $1 limit 100`.
Never `information_schema`, never sizes or counts in listings.

## Editing
Row identity = primary key, else non-null unique index, else read-only. Result columns map to
table columns via `PQftable`/`PQftablecol`. Staged changes are keyed by identity, not row index.
Apply: `BEGIN; UPDATE .. WHERE key=.. AND xmin=.. RETURNING ..;` each must affect exactly 1 row,
else `ROLLBACK`. Parameters are bound (`PQsendQueryParams`); the preview renders quoted literals.
Inside a user's manual transaction, apply uses a SAVEPOINT instead of BEGIN.

## Widgets we must build (the ui package does not provide them)
1. **Grid**: app-owned row/column offsets, renders only visible cells, wheel via `on_input`.
   Column scrolling snaps to column boundaries at first.
2. **SQL editor**: `ui.doc.Document` + `on_input` (Text/Key/pointer), visible lines only,
   selection, clipboard, highlighting, IME composing. The largest UI work item.
3. Command palette, tree, context menus, tabs (drawn with ui/ui.kit).

## Storage
`~/Library/Application Support/Vein/` : `connections.json`, `state.json`, `log/*.jsonl`, catalog cache.
Scratch SQL: user-chosen folder (default `~/Documents/Vein/`). Passwords: Keychain only.
