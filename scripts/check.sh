#!/usr/bin/env bash
# The one verification command. Exits non-zero if anything fails, after running everything.
#
# `blood test` runs tests that use C code (nearly all of ours) one after another, and they mostly
# wait. So the test files are split into CHECK_JOBS groups that run at once, each in a slot
# (a store of its own), beside the checks that need no quiet. What measures time comes last, alone.
#
# usage: check.sh                  everything, before a merge
#        check.sh --quick          while working: the tests of what is not committed yet, in seconds
#        check.sh --quick ARGS...  these tests: files, or -k TEXT as in `-k '[DATA-20]'`
# VEIN_SHARD=2/3 runs the second third of the test files, for CI; the first third also runs all the other checks.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
quick=
case "${1:-}" in
  --quick) quick=1 ;;
  "") ;;
  *) echo "usage: scripts/check.sh [--quick [blood test arguments...]]" >&2; exit 2 ;;
esac
shard=${VEIN_SHARD:-1/1}; part=${shard%/*}; parts=${shard#*/}
if ! [[ "$shard" =~ ^[1-9][0-9]*/[1-9][0-9]*$ ]] || [ "$part" -gt "$parts" ]; then echo "check: VEIN_SHARD is $shard, not as 2/3" >&2; exit 2; fi
mkdir -p .local
# Two runs at once would drop each other's databases: the second waits.
if [ -z "${CHECK_LOCKED:-}" ]; then
  export CHECK_LOCKED=1
  if command -v flock >/dev/null; then exec flock -o .local/check.lock "$ROOT/scripts/check.sh" "$@"; fi
  if command -v lockf >/dev/null; then exec lockf -k .local/check.lock "$ROOT/scripts/check.sh" "$@"; fi
fi
# Homebrew's PostgreSQL 16, unless PG_BIN names another. The tests need its pg_dump on PATH too.
if [ -z "${PG_BIN:-}" ]; then
  for d in /opt/homebrew/opt/postgresql@16/bin /usr/local/opt/postgresql@16/bin; do
    if [ -x "$d/initdb" ]; then export PG_BIN="$d"; break; fi
  done
fi
if [ -n "${PG_BIN:-}" ]; then export PATH="$PG_BIN:$PATH"; fi
export PATH="$HOME/.blood/bin:$PATH"
# Not set for the tests: libpq would use it where a test means to have no password.
unset PGPASSWORD

# Half the cores, since Postgres and the compiler want some too, and 4 GB for each group.
cores=$(getconf _NPROCESSORS_ONLN)
if [ "$(uname -s)" = Darwin ]; then gb=$(($(sysctl -n hw.memsize) >> 30)); else gb=$(($(awk '/^MemTotal/ { print $2 }' /proc/meminfo) >> 20)); fi
jobs=$((cores / 2)); [ $jobs -le $((gb / 4)) ] || jobs=$((gb / 4))
[ $jobs -le 6 ] || jobs=6
[ $jobs -ge 1 ] || jobs=1
jobs=${CHECK_JOBS:-$jobs}

scripts/pg-test.sh start >/dev/null
scripts/pg-test.sh start-tls >/dev/null
scripts/ssh-test.sh start >/dev/null
if [ "$(scripts/pg-test.sh psql -d postgres -tAc "select count(*) from pg_database where datname='bigcat'")" = 0 ]; then
  scripts/pg-test.sh seed-big
fi

if [ -n "$quick" ]; then
  shift
  blood check
  if [ $# = 0 ]; then
    # Test files that changed, the tests beside any code that did, and one pass through the app.
    # Nobody can tell which other UI tests a change concerns: name those, or run everything.
    changed=$({ git diff --name-only HEAD -- pkg; git ls-files -o --exclude-standard -- pkg; } | sort -u)
    if [ -z "$changed" ]; then echo "nothing under pkg/ has changed since the last commit"; exit 0; fi
    picked=$(while read -r f; do
      case "$f" in
        (pkg/testkit/*_tests.blood) if [ -f "$f" ]; then echo "$f"; fi ;;
        (pkg/perf/* | pkg/testkit/*) ;;
        (*) ls "$(dirname "$f")"/*_tests.blood 2>/dev/null || true ;;
      esac
    done <<<"$changed"; echo pkg/testkit/e2e_tests.blood)
    # Unquoted: a list of paths, which have no spaces.
    set -- $(sort -u <<<"$picked")
    printf 'testing %s\n' "$@"
  fi
  blood test --timeout 90 "$@"
  echo "QUICK CHECK PASSED ($SECONDS s): run scripts/check.sh before a merge"
  exit
fi

logs=.local/check; rm -rf "$logs"; mkdir -p "$logs"
trap 'kill $(jobs -p) 2>/dev/null || true' EXIT
trap 'exit 130' INT TERM

# step NAME COMMAND...: one line when it passes, all its output when it does not.
step() {
  local name=$1 from=$SECONDS log; shift
  log="$logs/$(echo "$name" | tr -c 'a-zA-Z0-9\n' '-').log"
  if "$@" >"$log" 2>&1; then
    echo "ok    $name ($((SECONDS - from)) s)"
  else
    { echo "FAIL  $name ($((SECONDS - from)) s)"; grep -vE '^ *[0-9]+ ms  |^  pass |\) vm$' "$log" | sed 's/^/      /'; } >"$log.failed"
    cat "$log.failed"
  fi
}
# 90 s a test: a machine whose disk stalls has not found a bug.
tests() { local slot=$1; shift; blood --slot "$slot" test --timeout 90 --slowest 100000 "$@"; }
budgets() { BLOOD_JOBS=1 blood test --release --show-output --timeout 90 pkg/perf; }
poc() { cd "$ROOT/poc/$1"; blood check; if [ "$1" = pqpoc ]; then blood run; else blood test; fi; }
# `step` tests its command, which turns `set -e` off inside a function: a new shell has it on.
export -f poc; export ROOT

# Every machine of a sharded run makes the same plan, and takes its own lines of it.
whole=$(scripts/test-shards.sh $((jobs * parts)))
plan=$(sed -n "$(((part - 1) * jobs + 1)),$((part * jobs))p" <<<"$whole")
n=0
while read -r files; do
  n=$((n + 1))
  # Unquoted: a list of paths, which have no spaces.
  step "tests $n" tests "check$n" $files &
done <<<"$plan"
(
  step "blood check" blood check
  if [ "$part" != 1 ]; then exit; fi
  if [ "$(uname -s)" = Linux ]; then step "shim.c" scripts/shim-test.sh; fi
  step "vein_keys.h" scripts/vein-keys-test.sh
  step "mac-app.sh" scripts/mac-app-test.sh
  step "next-version.sh" scripts/version-test.sh
  step "trace" scripts/trace.sh
  for p in uipoc edpoc slice pqpoc; do step "poc $p" bash -euo pipefail -c "poc $p"; done
) &
wait
if [ "$part" = 1 ]; then
  # The budgets are for a release build.
  step "perf" budgets
  step "native watch.c" scripts/native-test.sh
fi

scripts/test-shards.sh --record "$logs"/tests-*.log
# A test in a file that the plan does not know would be left out without a word.
listed() { blood test --list "$@" | sed -n 's/^ok listed=\([0-9]*\) .*/\1/p'; }
ran=$(cat "$logs"/tests-*.log | sed -n 's/.*listed=[0-9]* picked=\([0-9]*\) .*/\1/p' | awk '{ n += $1 } END { print n + 0 }')
# Unquoted: lists of paths.
mine=$(listed $plan); planned=$(listed $whole); budgets=$(listed pkg/perf); all=$(listed)
failed=$(find "$logs" -name '*.failed' | wc -l)
if [ "$ran" != "$mine" ]; then echo "FAIL  $ran tests were run of $mine"; failed=$((failed + 1)); fi
if [ $((planned + budgets)) != "$all" ]; then echo "FAIL  $((planned + budgets)) tests are planned of $all"; failed=$((failed + 1)); fi
if [ "$failed" -gt 0 ]; then echo "$((failed)) CHECKS FAILED ($SECONDS s); logs in $logs"; exit 1; fi
if [ "$parts" -gt 1 ]; then echo "SHARD $shard PASSED ($mine of $all tests, $SECONDS s)"; exit; fi
echo "ALL CHECKS PASSED ($all tests, $SECONDS s)"
