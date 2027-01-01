#!/usr/bin/env bash
# A database to try Vein on, in the local test Postgres: made-up data, an empty table to import
# into, and large CSV files for it. Run again to start over; it replaces vein_demo.
# usage: scripts/demo-db.sh [rows]     (rows in the CSV, 1000000 by default)
set -euo pipefail
unset PGPASSWORD
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
ROWS="${1:-1000000}"
[[ "$ROWS" =~ ^[0-9]+$ ]] || { echo "rows must be a number" >&2; exit 1; }
# The server pg-test.sh starts, on its port, and no other: libpq would follow these elsewhere.
unset PGHOSTADDR PGHOST PGPORT PGSERVICE
SERVER="postgres://postgres:testpw@127.0.0.1:${PGTEST_PORT:-54329}"
OUT="$ROOT/.local/demo"
"$ROOT/scripts/pg-test.sh" start >/dev/null
mkdir -p "$OUT"

psql "$SERVER/postgres" -qc "drop database if exists vein_demo with (force)" 2>/dev/null
psql "$SERVER/postgres" -qc "create database vein_demo"
psql "$SERVER/vein_demo" -q -v ON_ERROR_STOP=1 -f "$ROOT/scripts/demo-seed.sql"
psql "$SERVER/vein_demo" -q -v ON_ERROR_STOP=1 -c "create table clinic.donor_import(id bigint primary key generated always as identity, name text not null, blood_type clinic.blood_type not null, city text, born date not null, visits int not null, nickname text, notes text)"

# Commas, quotes, line breaks, accents, NULL (nothing) and empty text ("") are all in here.
psql "$SERVER/vein_demo" -q -v ON_ERROR_STOP=1 > "$OUT/donors.csv" <<SQL
copy (
  select (array['Mina','Lucy','Arthur','Carmilla','Orlok','Selene','Zoë','Björn'])[1 + n % 8] || ' ' || (array['Harker','Westenra','Morris','Karnstein','Graf','Țepeș'])[1 + n % 6] || ' #' || n as name,
    (array['O+','O-','A+','A-','B+','B-','AB+','AB-'])[1 + (n * 7) % 8] as blood_type,
    (array['Whitby','Sighisoara','Wismar','Forks','New Orleans','Washington, D.C.'])[1 + n % 6] as city,
    date '1960-01-01' + (n % 15000) as born,
    n % 15 as visits,
    case n % 5 when 0 then 'The "Count"' when 1 then '' end as nickname,
    case when n % 97 = 0 then E'Fainted.\nPolitely, though.' when n % 13 = 0 then 'Asked for a biscuit, twice' end as notes
  from generate_series(1, $ROWS) n
) to stdout with (format csv, header)
SQL
# The same file with one impossible date halfway down, to see an import refuse it.
awk -v at=$((ROWS / 2)) 'BEGIN { FS = OFS = "," } NR == at && NF >= 7 { for (i = 1; i <= NF; i++) if ($i ~ /^[0-9]{4}-[0-9]{2}-[0-9]{2}$/) { $i = "1999-02-30"; break } } { print }' "$OUT/donors.csv" > "$OUT/donors-bad-row.csv"

echo "database: vein_demo on 127.0.0.1:54329, user postgres, password as in scripts/pg-test.sh"
ls -lh "$OUT"/*.csv
