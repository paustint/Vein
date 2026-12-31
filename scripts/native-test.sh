#!/usr/bin/env bash
# Tests pkg/native/watch.c: the stall watch and the crash record.
set -euo pipefail
ulimit -c 0
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
cat > "$work/t.c" <<'C'
#include "native.h"
#include <signal.h>
#include <string.h>
#include <unistd.h>
static void doing(const char *s) { vein_native_doing((const uint8_t *)s, strlen(s)); }
int main(int argc, char **argv) {
    (void)argc;
    if (!vein_native_watch((const uint8_t *)argv[1], strlen(argv[1]), 200)) return 9;
    doing("quick"); usleep(60000); doing("");
    usleep(500000); // Waiting for events is not a stall.
    doing("reading a file"); usleep(600000); doing(""); usleep(200000);
    vein_native_log("two\nlines");
    if (argv[2][1] == 'r') raise(SIGSEGV);
    return 0;
}
C
"${CC:-clang}" -std=gnu11 -Wall -Wextra -Werror -I"$ROOT/pkg/native" "$work/t.c" "$ROOT/pkg/native/watch.c" -lpthread -o "$work/t"
fail() { echo "native-test: $*" >&2; cat "$work/log" >&2; exit 1; }
"$work/t" "$work/log" calm || fail "exit $?"
[ "$(grep -c 'stall: no answer' "$work/log")" = 1 ] || fail "one stall expected"
grep -Eq '^20[0-9-]+T[0-9:.]+Z stall: over after [5-8][0-9][0-9] ms \(reading a file\)$' "$work/log" || fail "no end of the stall"
grep -q 'two lines$' "$work/log" || fail "a line break was let through"
[ "$(ls -l "$work/log" | cut -c1-10)" = -rw------- ] || fail "the log is open to others"
code=0; "$work/t" "$work/log" crash 2>/dev/null || code=$?
[ "$code" = 139 ] || fail "a crash must still end the program as one, not with $code"
grep -q '^crash: signal 11$' "$work/log" || fail "no crash recorded"
echo ok
