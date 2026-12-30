# Vein

A fast PostgreSQL client for macOS, written in [Blood](https://github.com/anomalyco/blood).

> **Alpha. Never yet built or run on macOS.** It has only run headless on Linux. It can change and
> delete data, so do not point it at a database you care about.

## What it does
- Stays quick with hundreds of schemas: nothing is loaded until you open it.
- Multiple windows and connections, with visible read-only and production modes.
- Paged tables with filtering and sorting, inline edits staged and previewed as SQL, conflict
  detection, manual transactions.
- SQL editor with scratch files on disk, autocomplete, EXPLAIN and a statement log.
- Copy as INSERT/UPDATE/JSON/CSV/Markdown, CSV/JSON import and export, `pg_dump`/`pg_restore`.
- SSH tunnels and TLS.

## Build
The binary and package are still called `dbx` while the rename is in progress.

    blood check
    blood build dbx.main --release -o vein

macOS setup and the checklist of untested things are in [docs/MAC.md](docs/MAC.md).

## Tests
`scripts/check.sh` runs everything against throwaway Postgres and SSH servers on localhost. The
setup scripts assume Ubuntu. How testing works: [docs/TESTING.md](docs/TESTING.md).

## Status
[docs/STATUS.md](docs/STATUS.md) says what works, what is unproven and what is next. The code was
written by AI agents; review findings are kept in [docs/](docs/).
