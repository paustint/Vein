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
# Two runs at once would drop each other's databases: the second waits, where flock exists.
# 90 s a test: a machine whose disk stalls has not found a bug.
alone() { if command -v flock >/dev/null; then flock -o "$ROOT/.local/check.lock" "$@"; else "$@"; fi; }
echo "== app (all packages)"; (cd "$ROOT" && blood check && alone blood test --timeout 90 --skip-tag perf)
# The budgets one at a time and with nothing beside them, or they measure the other tests.
echo "== budgets"; (cd "$ROOT" && BLOOD_JOBS=1 alone blood test --timeout 90 --tag perf)
if [ "$(uname -s)" = Linux ]; then echo "== shim.c"; "$ROOT/scripts/shim-test.sh"; fi
echo "== vein_keys.h"; "$ROOT/scripts/vein-keys-test.sh"
echo "== native/watch.c"; "$ROOT/scripts/native-test.sh"
echo "== mac-app.sh"; "$ROOT/scripts/mac-app-test.sh"
for p in "$ROOT"/poc/{uipoc,edpoc,slice}; do
  echo "== ${p#"$ROOT"/}"; (cd "$p" && blood check && blood test)
done
# Not the left side of `&&`: a failure there would not stop the script.
echo "== poc/pqpoc"; (cd "$ROOT/poc/pqpoc" && blood check && blood run >/dev/null 2>&1)
echo ok
"$ROOT/scripts/trace.sh"
echo "ALL CHECKS PASSED"
