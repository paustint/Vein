#!/usr/bin/env bash
# Splits the test files into N groups that should take equally long, one group a line.
# usage: test-shards.sh N                 plan, from the times of the last run where there are any
#        test-shards.sh --record LOG...   keep the times that `blood test --slowest` printed
#
# A file is never split: its tests may share a database, and no two files do (checked here).
# pkg/perf is left out: it measures time, so check.sh runs it with nothing beside it.
set -euo pipefail
export LC_ALL=C
cd "$(dirname "$0")/.."
times=.local/test-times.tsv # milliseconds, tab, package.name
mkdir -p .local; touch "$times"

if [ "$1" = --record ]; then
  shift
  # Later lines win, so a test that did not run keeps the time it had.
  cat "$times" <(sed -nE "s/^ *([0-9]+) ms  (.+)\$/\1"$'\t'"\2/p" "$@") |
    awk -F '\t' '{ ms[$2] = $1 } END { for (n in ms) print ms[n] "\t" n }' | sort -t $'\t' -k2 > "$times.new"
  mv "$times.new" "$times"
  exit
fi

costs=$(awk -v times="$times" '
  BEGIN { while ((getline line < times) > 0) { tab = index(line, "\t"); known[substr(line, tab + 1)] = substr(line, 1, tab - 1) } }
  FNR == 1 { split(FILENAME, part, "/"); package = part[2] }
  package == "perf" { next }
  match($0, /^test "([^"\\]|\\.)*"/) {
    name = package "." substr($0, 7, RLENGTH - 7)
    # A test not timed yet: about a second where it drives the app, next to nothing elsewhere.
    guess = package == "testkit" || package == "runtime" ? 1000 : 20
    cost[FILENAME] += name in known ? known[name] : guess
  }
  {
    rest = $0; before = ""
    while (match(rest, /dbx_[a-z0-9]+_[a-z0-9_]+/)) {
      db = substr(rest, RSTART, RLENGTH)
      if (RSTART > 1) before = substr(rest, RSTART - 1, 1)
      rest = substr(rest, RSTART + RLENGTH)
      if (before !~ /[A-Za-z0-9_]/) {
        if (!(db in owner)) owner[db] = FILENAME
        else if (owner[db] != FILENAME) {
          print FILENAME " and " owner[db] " both use the database " db ": give one another name" > "/dev/stderr"
          bad = 1; exit
        }
      }
      before = substr(db, length(db))
    }
  }
  END { if (bad) exit 1; for (f in cost) print cost[f] "\t" f }
' pkg/*/*_tests.blood)

# The longest first, each to the group with the least so far.
sort -t $'\t' -k1,1nr -k2 <<<"$costs" | awk -F '\t' -v n="$1" '
  { g = 1; for (i = 2; i <= n; i++) if (sum[i] + 0 < sum[g] + 0) g = i
    sum[g] += $1; files[g] = files[g] (files[g] == "" ? "" : " ") $2 }
  END { for (i = 1; i <= n; i++) if (files[i] != "") print files[i] }'
