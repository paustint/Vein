# Testing: an agent must be able to verify everything

## Layers
| Layer | What | Needs | Where |
|---|---|---|---|
| T1 unit/property | update, SQL generation, quoting, paging, CSV, staged edits (`verify.property` for quoting and round trips) | nothing | every platform |
| T2 database | pq wrapper, catalog queries, edit apply/conflict, import/export | test Postgres | every platform |
| T3 UI headless | `ui.Scene`: real pointer/key events, assert on state, `rect_of`, on-screen text from `w.a11y.curr.name_bytes()`, `ui.lint_layout` | nothing (no display) | every platform |
| T4 scenario | T3 + T2 together: whole user journeys through testkit | test Postgres | every platform |
| T5 budgets | PERF-* as assertions; query-count assertions from the query log | test Postgres | release build |
| T6 macOS smoke | built app renders (`--headless-render out.png`), agent views the PNG; launch, two windows, Keychain, clipboard | a Mac | macOS only |

T1-T5 run on Linux/WSL2 today. **T6 cannot run off macOS.** Anything only T6 can show
(native window behaviour, fonts, feel) is listed in STATUS.md until checked on a Mac.

## Screenshots on Linux (looking at the UI without a Mac)
`scripts/screenshot.sh <package.main> <out.png> [frames]` builds the app and renders it with
software Vulkan; open the PNG to check layout. First use runs `scripts/setup-linux-render.sh`
(no sudo, about 300 MB under `.local/linux-render/`, needs network). Example:
`scripts/screenshot.sh uipoc.main /tmp/uipoc.png` (1200x800 pt at 2x).
It draws the app's initial state only, with FreeType fonts and the Linux shell: good for layout,
colour and text, not a substitute for T6. Tried with `ui.run` apps, not yet with `ui.app.Runner`.
Not part of `scripts/check.sh`.

## Rules
- A requirement is done when a test whose name starts with `[ID]` passes:
  `test "[EDIT-04] a concurrent update is reported as a conflict" { ... }`.
  `scripts/trace.sh` fails if ROADMAP.md ticks an ID that no test names.
- `scripts/vein-keys-test.sh` compiles the table of system chords, `scripts/native-test.sh` the stall watcher; both are part of `check.sh`.
- `scripts/check.sh` is the one command; it must pass, in CI, before work is merged. It runs everything, then
  lists what failed; the full output of each part is in `.local/check/`.
- `check.sh` splits the test files into groups that run at once (`CHECK_JOBS=N`, by default half the cores and at most 6),
  balanced by the times of the last run (`scripts/test-shards.sh`). So no two test files may use one database
  or role (the script refuses a shared `dbx_` name), and a test may not count on a statement being quick: hold it
  with a lock or a long `pg_sleep` that is stopped. `pkg/perf` and `native-test.sh` measure time and run last, alone.
- While working: `scripts/check.sh --quick`, 4 to 8 s. It runs the tests of what is not committed yet: changed test files, the tests
  beside changed code, and `e2e_tests.blood`. It cannot tell which other UI tests a change in `pkg/app` concerns, so name those:
  `scripts/check.sh --quick pkg/testkit/related_tests.blood`, or `--quick -k '[DATA-20]'`. `--slowest 10` says where the time goes.
- UI assertions go through events and visible text, not just direct state pokes.
- After changing state outside an input event, call `w.invalidate()` before repainting.
- Keep `app` (Runner glue) thin: `Runner` cannot open windows on a Linux box without
  Wayland/XCB headers, so logic there is not covered by T3/T4.
- Fixtures are scripts, deterministic, and disposable (`scripts/pg-test.sh`).
- Never point tests at a non-local database.

## CI
`.github/workflows/ci.yml` runs on every pull request and every push to `main`:
- **Checks (Linux)** and **Checks (macOS)**: `scripts/check.sh`, as it runs on a desk. Server logs are kept when it fails.
  macOS is split over three machines with `VEIN_SHARD=1/3` and so on; the first also runs everything but the test groups.
- **Vein.app**: `scripts/mac-app.sh`. The bundle is attached to the run for 14 days, signed ad hoc.

`scripts/install-blood.sh` installs the toolchain `workspace.blood` pins. After raising the version, put the new archives' checksums
(the release's `SHA256SUMS.txt`) in `scripts/blood.sha256`. Changes go to `main` through a pull request.

## Debug aids to build early (M1)
`--script <file>`: run a recorded list of Msgs/inputs headlessly and dump state, screen
text and query log. Lets an agent reproduce a user's bug report without a display.
