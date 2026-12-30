# Status  (rewrite this at the end of every session; keep it short)

**Phase:** feature-complete for most of the spec on Linux, headless. **Never run on macOS.**
**Last updated:** 2026-12-29

## Works (`scripts/check.sh`: 243 tests, trace ok)
The app (`pkg/dbx`) over real Postgres: connect, lazy catalog on 300 schemas, paging grid with
filters and sort, staged edits with preview and conflict detection, transactions, scratch SQL
files, completion, EXPLAIN, copy special, import/export, pg_dump, table DDL, multiple windows,
restore after restart. Release budgets on the fixture: sidebar 12 ms, expand 1 ms, search 9 ms,
300-row page 4 ms. Two code reviews found 40 problems; all are fixed with tests (`REVIEW-2026-12-29.md`).
A third, independent review (Opus) of the data-safety paths is in progress.

## Not proven
- Anything on macOS: build, windows, fonts, input, IME, clipboard, Keychain, native quit/close,
  finding Homebrew `pg_dump`. `shim.c` uses pthreads and `poll`. See `MAC.md`.
- `pkg/dbx/main.blood` (window loop, Keychain, clipboard) has no tests.
- TLS and SSH are tested against local throwaway servers only (`pg-test.sh start-tls`, `ssh-test.sh`).
- Memory: one window measured 207 MB peak on Linux with a software GPU, over the 200 MB budget.
  About half is the software renderer. Measure on the Mac.

## Known limits
- Query export streams the full result only for a single read-only statement; otherwise the rows kept.
- A table export without a sort has no `ORDER BY`.
- In manual commit, `commit; delete ...` run as one batch autocommits the delete (production asks first).
- Rows are copied out of libpq whole (ARCHITECTURE says they should be lazy).
- Restore does not bring back window position (size, filters, sort and WHERE do come back).
- A connection's startup SQL is saved as typed, including any password in it.
- WHERE history written before the password filter existed is not scrubbed.

## Next
1. Fix what the Opus review finds.
2. M0 on a Mac (`MAC.md` has the checklist). Fix what breaks.

## Waiting on the user
- Try it on a Mac.
- A name for the app (`dbx` is a placeholder).
- Git: the repo is initialised, nothing is committed.
