<p align="center">
  <img src="docs/art/banner.svg" alt="Vein: a Postgres client that only reads what you actually open. Written in Blood." width="100%">
</p>

<p align="center"><b>Tap straight into your database.</b><br>
A native PostgreSQL client for macOS, written in <a href="https://github.com/anomalyco/blood">Blood</a>. Early alpha.</p>

<img src="docs/art/divider.svg" alt="" width="100%">

## Why it exists

Some database tools haemorrhage memory. Others read all 300 of your schemas before they let you
look at one table. Vein opens what you open, and nothing else.

## Anatomy

| | |
|---|---|
| 🩸 **Circulation** | Lazy catalog and server-side table search. Pin, hide and filter schemas. |
| 🫀 **Heart** | Paged grid with inline editing. Changes are staged, shown as SQL, applied in one transaction, and checked so you don't trample someone else's write. |
| 🧠 **Nerves** | SQL editor with autocomplete, `EXPLAIN`, history, and scratch files that are real `.sql` files on disk. |
| 🛡️ **Immune system** | Read-only and production modes, manual commit, a confirmation before the scary ones, and a log of every statement sent. |
| 🔬 **Transfusions** | Copy as INSERT, UPDATE, JSON, CSV or Markdown. CSV/JSON import and export. `pg_dump` and `pg_restore`. |
| 🕳️ **Tunnels** | SSH and TLS. Multiple windows, each on its own connection. |

## Under the light

Open a table and type into it. Nothing leaves the building until you say so:

<img src="docs/art/table.png" alt="A table of donors with one cell edited and one row added, and a bar offering to review and apply the 2 changes" width="100%">

Say so, and you see the exact SQL first:

<img src="docs/art/review.png" alt="The review dialog, showing the UPDATE and the INSERT that will run in one transaction" width="100%">

Or go straight for the jugular:

<img src="docs/art/query.png" alt="A query with its results below, and table names offered under the word being typed" width="100%">

## Vital signs

Measured against a test database with 300 schemas and 6,000 tables (release build, local server, headless):

| Connect to usable sidebar | Expand a schema | Search every table | Open a 300-row page |
|:-:|:-:|:-:|:-:|
| **12 ms** | **1 ms** | **9 ms** | **4 ms** |

<img src="docs/art/divider.svg" alt="" width="100%">

## Draw blood

    blood check
    blood build dbx.main --release -o vein

Setup for macOS is in [docs/MAC.md](docs/MAC.md). The package inside is called `dbx`, from before it had a pulse.

## Under the skin

- `scripts/check.sh` drives the real app through UI events against throwaway Postgres and SSH
  servers. The setup scripts currently assume Ubuntu. See [docs/TESTING.md](docs/TESTING.md).
- [docs/STATUS.md](docs/STATUS.md): where the project is and what is next.
- [docs/spec/PRODUCT.md](docs/spec/PRODUCT.md): what it is meant to do.
- `scripts/art.py` draws the art above, and `scripts/shots.sh` takes the pictures. The donors are fictional.
