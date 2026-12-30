#!/usr/bin/env bash
# The one verification command. Exits non-zero if anything fails.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
export PATH="$HOME/.blood/bin:$PATH"
# Not set for the tests: libpq would use it where a test means to have no password.
unset PGPASSWORD
"$ROOT/scripts/pg-test.sh" start >/dev/null
"$ROOT/scripts/pg-test.sh" start-tls >/dev/null
"$ROOT/scripts/ssh-test.sh" start >/dev/null
if [ "$(PGPASSWORD=testpw "$ROOT/scripts/pg-test.sh" psql -d postgres -tAc "select count(*) from pg_database where datname='bigcat'")" = 0 ]; then
  "$ROOT/scripts/pg-test.sh" seed-big
fi
echo "== app (all packages)"; (cd "$ROOT" && blood check && blood test)
if [ "$(uname -s)" = Linux ]; then echo "== shim.c"; "$ROOT/scripts/shim-test.sh"; fi
echo "== mac-app.sh"; "$ROOT/scripts/mac-app-test.sh"
for p in "$ROOT"/poc/{uipoc,edpoc,slice}; do
  echo "== ${p#"$ROOT"/}"; (cd "$p" && blood check && blood test)
done
echo "== poc/pqpoc"; (cd "$ROOT/poc/pqpoc" && blood check && blood run >/dev/null 2>&1) && echo ok
"$ROOT/scripts/trace.sh"
echo "ALL CHECKS PASSED"
