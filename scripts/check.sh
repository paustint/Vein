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
# VEIN_SHARD=2/3 runs the second third of the tests, for CI; the first also runs the rest of this script.
shard=${VEIN_SHARD:-1/1}; part=${shard%/*}; parts=${shard#*/}
[[ "$shard" =~ ^[1-9][0-9]*/[1-9][0-9]*$ ]] && [ "$part" -le "$parts" ] || { echo "check: VEIN_SHARD is $shard, not as 2/3" >&2; exit 2; }
app_tests() {
  if [ "$parts" = 1 ]; then alone blood test --timeout 90 --skip-tag perf; return; fi
  local names=() line n=0 listed
  listed=$(blood test --list --skip-tag perf) || return 1
  while IFS= read -r line; do
    n=$((n + 1)); [ $((n % parts + 1)) != "$part" ] || names+=(-k "$line")
  done < <(printf '%s\n' "$listed" | sed -n 's/ (depth [0-9]*, [A-Za-z]*).*$//p' | LC_ALL=C sort)
  [ "${#names[@]}" -gt 0 ] || { echo "check: no tests in shard $shard" >&2; return 1; }
  local want=$((${#names[@]} / 2))
  echo "shard $shard: $want of $n tests"
  local out="$ROOT/.local/shard.log"
  alone blood test --timeout 90 --exact "${names[@]}" 2>&1 | tee "$out" || return 1
  # Every name has to have been found.
  grep -q " picked=$want " "$out" || { echo "check: not all of shard $shard was run" >&2; return 1; }
}
echo "== app (all packages)"; cd "$ROOT"; blood check; app_tests
if [ "$part" != 1 ]; then echo "SHARD $shard PASSED"; exit 0; fi
# The budgets in a release build, one at a time and with nothing beside them, or they measure the other tests.
echo "== budgets"; (cd "$ROOT" && BLOOD_JOBS=1 alone blood test --release --show-output --timeout 90 --tag perf)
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
