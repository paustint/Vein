# Roadmap

Each milestone ends with something runnable and `scripts/check.sh` green.
Tick `[x]` only when a `[ID]` test exists and passes (`scripts/trace.sh` enforces it).
A tick means "passes headless on Linux". Nothing is verified on macOS until M0 is done.

Not ticked on purpose: CONN-03 (real Keychain untried), PERF-06 (memory, see STATUS).

## M0 Mac bring-up and go/no-go  (needs a Mac; do first)
- [ ] Toolchain on macOS: Blood 0.0.26, Xcode CLT, `brew install libpq` + `brew link --force libpq`
- [ ] `scripts/check.sh` green on macOS
- [ ] `poc/slice` opens two real windows; queries return through fd wake
- [ ] `--headless-render` produces a PNG an agent can read
- [ ] Hands-on: text quality, trackpad scroll, typing latency, IME, cmd-W/cmd-Q behaviour
- [ ] Spike: package a `.app` bundle with libpq and its dylibs
- **Go/no-go:** if fonts, scrolling or input feel wrong and cannot be fixed, stop and
  reconsider the UI layer (core/pq/runtime design carries over).

## M1 Skeleton and harness
- [ ] Workspace with packages from ARCHITECTURE.md, pinned toolchain, git history
- [ ] pq wrapper: async connect (incl. failures), params, multi-result, cancel, lazy cell access
- [ ] testkit: scene driver, effect runner, `--script` replay, state/screen/log dump
- [x] LOG-01 (built in from the start)
- [x] CONN-07  - [x] CONN-08

## M2 Connect and browse
- [x] CONN-01  - [x] CONN-02  - [ ] CONN-03  - [x] CONN-04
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
- [x] EDIT-09  - [x] EDIT-10  - [x] SQL-11  - [x] IO-06 (the panels themselves are unseen until the Mac)

## M7 P2
- [x] CAT-08  - [x] DDL-01
- [x] WIN-06  - [x] CAT-09  - [x] CAT-10  - [x] CAT-11  - [x] DDL-02  - [x] DDL-03

## Risks
| Risk | Level | Mitigation |
|---|---|---|
| Nothing has run on macOS yet | High | M0 first |
| Editor widget (selection, IME, clipboard) is big | High | scope in M4; append-only POC is not proof of the full thing |
| Blood pre-alpha breakage or bugs | Medium | pin version; keep core plain |
| libpq bundling/signing on macOS | Medium | M0 spike |
| COPY and streaming over non-blocking libpq unproven | Medium | spike before IO-03/04 |
| Column scrolling snaps rather than glides | Low | revisit after M3 |
| DNS lookup inside PQconnectStart blocks | Low | measure; resolve separately if needed |
