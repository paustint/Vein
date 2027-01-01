<p align="center">
  <img src="docs/art/banner.svg" alt="Vein: a PostgreSQL client for macOS that stays fast with thousands of tables. Written in Blood." width="100%">
</p>

Vein is a native PostgreSQL client for macOS, written in [Blood](https://github.com/anomalyco/blood).
It is an early alpha. There is no download yet, so you build it from source.

<img src="docs/art/divider.svg" alt="" width="100%">

## Why

Many database clients read the whole catalog when they connect. On a database with hundreds of
schemas you wait for that before you can open a single table, and again after every refresh.

Vein reads the catalog as you browse it:

- Connecting fetches the schema names.
- Expanding a schema fetches that schema's tables.
- Opening a table fetches its columns and one page of rows.
- Table search is a single query on the server, so it also finds tables in schemas you have not expanded.
- Row totals are the server's estimates until you ask for an exact count.

Timings on a test database with 300 schemas and 6,000 tables (release build, headless, local
server, so no network time):

| Connect to usable sidebar | Expand a schema | Search every table | Open a 300-row page |
|:-:|:-:|:-:|:-:|
| 12 ms | 1 ms | 9 ms | 4 ms |

## Screenshots

Edits are staged in the grid. The bar below it counts them.

<img src="docs/art/table.png" alt="A table of donors with one cell edited and one row added, and a bar offering to review and apply the 2 changes" width="100%">

Review shows the SQL before it runs. Applying it is one transaction.

<img src="docs/art/review.png" alt="The review dialog, showing the UPDATE and the INSERT that will run in one transaction" width="100%">

The query editor completes schema, table and column names.

<img src="docs/art/query.png" alt="A query with its results below, and table names offered under the word being typed" width="100%">

## Features

- **Browsing.** Table search across all schemas. Pin, hide and filter schemas. A structure view
  with columns, indexes, constraints and DDL.
- **Editing.** A paged grid with inline editing. An `UPDATE` or `DELETE` checks that the row has
  not changed since it was loaded, and reports a conflict if it has.
- **Queries.** Autocomplete, `EXPLAIN`, history, and find and replace. Query tabs are `.sql` files
  in `~/Documents/Vein`.
- **Safety.** Read-only connections. Production connections start in manual commit and ask before
  a statement that writes. `DROP`, `TRUNCATE`, and `UPDATE` or `DELETE` without `WHERE` ask on any
  connection. Vein judges a statement by its text, so a write made inside a function is not
  detected, and a connection's startup SQL runs without asking. A log lists the statements Vein sent.
- **Import and export.** Copy rows as `INSERT`, `UPDATE`, JSON, CSV or Markdown. Import CSV and
  JSON. Export CSV, JSON and SQL. Run `pg_dump` and `pg_restore`.
- **Connections.** TLS, SSH tunnels through the system `ssh`, and passwords in the macOS Keychain.
  Each window has its own session.

[docs/GUIDE.md](docs/GUIDE.md) is the user guide, with every shortcut.

<img src="docs/art/divider.svg" alt="" width="100%">

## Build

Vein needs the Xcode command line tools, libpq and Blood. [docs/MAC.md](docs/MAC.md) has the
setup, and the script that builds `Vein.app`.

    blood check
    blood build dbx.main --release -o vein

The package is named `dbx`, the project's name before it was Vein.

## Development

- `scripts/check.sh` runs the tests, which drive the app through UI events against throwaway
  Postgres and SSH servers. The setup scripts assume Ubuntu. See [docs/TESTING.md](docs/TESTING.md).
- [docs/STATUS.md](docs/STATUS.md) says what works and what is not yet proven.
- [docs/spec/PRODUCT.md](docs/spec/PRODUCT.md) lists the requirements.
- `scripts/art.py` draws the banner and the icon, and `scripts/shots.sh` takes the screenshots.
  The data in them is made up.
