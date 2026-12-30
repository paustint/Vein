#!/usr/bin/env bash
# C tests of pkg/pq/shim.c (Linux). The test Postgres must be running.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
"${CC:-cc}" -std=gnu11 -Wall -Wextra -Werror -Wno-unused-parameter \
    -I"$(pg_config --includedir)" "$ROOT/pkg/pq/shim_test.c" -o "$out/shim_test" -lpq -lpthread
"$out/shim_test"
