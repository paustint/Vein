# Roadmap

Each milestone ends with something runnable and `scripts/check.sh` green.
Tick `[x]` only when a `[ID]` test exists and passes (`scripts/trace.sh` enforces it).
A tick means "passes headless on Linux". The app has also been built and used on a Mac by its owner; what was
confirmed there is in `FEEDBACK-2026-12-30.md`, what was not is in STATUS.

Not ticked on purpose: PERF-06 (memory, see STATUS).

## M0 Mac bring-up  (the go was given: it runs and looks right)
- [x] Toolchain on macOS: Blood 0.0.26, Xcode CLT, `brew install libpq` + `brew link --force libpq`
- [x] `scripts/check.sh` green on macOS (with Homebrew's `postgresql@16`)
- [x] The app opens real windows and queries return (seen in the app itself, not `poc/slice`)
- [ ] `--headless-render` produces a PNG an agent can read
- [x] Hands-on: window buttons, sidebar scrolling, live repaint on resize, Browse… panels, saved passwords
- [ ] Hands-on, not reported yet: IME, typing latency, cmd-W/cmd-Q behaviour
- [ ] `.app` bundle with libpq and its dylibs: `scripts/mac-app.sh` exists and is tested with stand-ins; a run on a Mac is not recorded

## M1 Skeleton and harness
- [x] Workspace with packages from ARCHITECTURE.md, pinned toolchain, git history
- [x] pq wrapper: async connect (incl. failures), params, multi-result, cancel
- [ ] Lazy cell access (rows are copied out whole)
- [x] testkit: scene driver, effect runner
- [ ] `--script` replay with a state/screen/log dump
- [x] LOG-01 (built in from the start)
- [x] CONN-07  - [x] CONN-08

## M2 Connect and browse
- [x] CONN-01  - [x] CONN-02  - [x] CONN-03  - [x] CONN-04
- [x] CAT-01  - [x] CAT-02  - [x] CAT-03  - [x] CAT-04  - [x] CAT-05
- [x] WIN-01  - [x] WIN-02  - [x] WIN-04
- [x] PERF-01  - [x] PERF-02  - [x] PERF-05

## M3 Read data
- [x] DATA-01  - [x] DATA-02  - [x] DATA-03  - [x] DATA-04  - [x] DATA-05  - [x] DATA-06  - [x] DATA-07
- [x] IO-01  - [x] LOG-02  - [x] PERF-03  - [x] PERF-04

## M4 SQL editor and scratch files
- [x] SQL-01  - [x] SQL-02  - [x] SQL-03  - [x] SQL-04  - [x] SQL-05  - [x] SQL-06  - [x] SQL-07  - [x] SQL-08
- [x] WIN-03

## M5 Editing and safety  (end of P0: daily-driver release)
- [x] EDIT-01  - [x] EDIT-02  - [x] EDIT-03  - [x] EDIT-04  - [x] EDIT-05  - [x] EDIT-06  - [x] EDIT-07  - [x] EDIT-08
- [x] SAFE-01  - [x] SAFE-02  - [x] SAFE-03  - [x] IO-02

## M6 P1
- [x] IO-03  - [x] IO-04  - [x] IO-05  - [x] CONN-05  - [x] CONN-06
- [x] CAT-06  - [x] CAT-07  - [x] DATA-08  - [x] DATA-09  - [x] DATA-10
- [x] SQL-09  - [x] SQL-10  - [x] LOG-03  - [x] WIN-05  - [ ] PERF-06
- [x] SQL-12  - [x] LOG-04
- [x] EDIT-09  - [x] EDIT-10  - [x] SQL-11  - [x] IO-06

## M7 P2
- [x] CAT-08  - [x] DDL-01
- [x] WIN-06  - [x] CAT-09  - [x] CAT-10  - [x] CAT-11  - [x] DDL-02  - [x] DDL-03

## M8 What a Postico user would miss  (from `reviews/2026-12-30-antigravity-gaps.md`)
- [x] SQL-13  - [x] SQL-14  - [x] CONN-09  - [x] WIN-07  - [x] DATA-11  - [x] EDIT-11
- [x] DATA-12  - [x] DATA-13  - [x] DATA-14  - [x] DATA-15  - [x] DATA-16  - [x] EDIT-12  - [x] WIN-08  (CAT-07 grew triggers, comments, partitions, sizes)
- [x] CONN-10  - [x] EDIT-13  - [x] DATA-17  - [x] IO-07  (CAT-05 and IO-06 grew)
- [x] DDL-04  - [x] WIN-09  - [x] WIN-10
- [x] DATA-18  - [x] WIN-12  - [x] WIN-13  - [x] WIN-14  - [x] WIN-15  - [x] CONN-11  - [x] CONN-12  - [x] CAT-12  - [x] IO-08  - [x] LOG-05  - [x] WIN-16  - [x] WIN-17  - [x] WIN-18  - [x] WIN-19
- [x] EDIT-14  - [x] DATA-19  - [x] DATA-20  - [x] SQL-15  - [x] SQL-16
- [ ] WIN-11  (written; the decision table is tested, the rest needs a Mac)
- [ ] Still open from that list: one table in two tabs, an appearance that follows the system's

## Risks
| Risk | Level | Mitigation |
|---|---|---|
| Only one Mac has run it, and by hand: the tests have not run there | Medium | port `pg-test.sh`; see MAC.md |
| IME in the editor is untried on macOS | Medium | first check in MAC.md |
| Blood pre-alpha breakage or bugs | Medium | pin version; keep core plain |
| The bundle is signed ad hoc, not notarised: for this Mac only | Medium | a developer certificate, if it is to be shared |
| Column scrolling snaps rather than glides | Low | revisit after M3 |
