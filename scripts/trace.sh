#!/usr/bin/env bash
# Every ticked requirement in ROADMAP.md must be named by a test: test "[ID] ..."
# Also every ID in the spec must appear in the roadmap. usage: trace.sh [repo-root]
set -euo pipefail
ROOT="${1:-$(cd "$(dirname "$0")/.." && pwd)}"
ids='(CONN|WIN|CAT|DATA|EDIT|SQL|LOG|IO|SAFE|DDL|PERF)-[0-9]{2}'
fail=0
for id in $(grep -oE "^\| $ids " "$ROOT/docs/spec/PRODUCT.md" | grep -oE "$ids"); do
  grep -qE "\[.\] $id\b" "$ROOT/docs/ROADMAP.md" || { echo "trace: $id is in the spec but not the roadmap"; fail=1; }
done
done_ids=$(grep -oE "\[x\] $ids" "$ROOT/docs/ROADMAP.md" | grep -oE "$ids" || true)
named=$(grep -rhoE "test \"\[$ids\]" --include='*.blood' --exclude-dir=.local --exclude-dir=poc "$ROOT" | grep -oE "$ids" | sort -u)
for id in $done_ids; do
  grep -qx "$id" <<<"$named" \
    || { echo "trace: $id is ticked but no test names it"; fail=1; }
done
[ $fail = 0 ] && echo "trace ok ($(echo $done_ids | wc -w) done)"
exit $fail
