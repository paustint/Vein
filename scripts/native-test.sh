#!/usr/bin/env bash
# Tests pkg/native/watch.c: the stall watch and the crash record.
set -euo pipefail
ulimit -c 0
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
cat > "$work/t.c" <<'C'
#include "native.h"
#include <signal.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#ifdef __APPLE__
#include <CoreFoundation/CoreFoundation.h>
// As the app waits for events: the main queue is served.
static void idle(int ms) { CFRunLoopRunInMode(kCFRunLoopDefaultMode, ms / 1000.0, false); }
#else
static void idle(int ms) { usleep((useconds_t)ms * 1000); }
#endif
// On macOS the watcher first takes a stack sample, which lasts a second or more.
static void until_logged(const char *path, const char *what) {
    for (int i = 0; i < 300; i++) {
        char text[8192];
        FILE *f = fopen(path, "r");
        size_t n = f ? fread(text, 1, sizeof text - 1, f) : 0;
        if (f) fclose(f);
        text[n] = 0;
        if (strstr(text, what)) return;
        idle(100);
    }
}
static void doing(const char *s) { vein_native_doing((const uint8_t *)s, strlen(s)); }
int main(int argc, char **argv) {
    (void)argc;
    if (!vein_native_watch((const uint8_t *)argv[1], strlen(argv[1]), 200)) return 9;
    doing("quick"); usleep(60000); doing("");
    idle(500); // Waiting for events is not a stall.
    doing("reading a file"); usleep(600000); doing(""); until_logged(argv[1], "stall: over");
    vein_native_log("two\nlines");
    if (argv[2][1] == 'r') raise(SIGSEGV);
    return 0;
}
C
frameworks=(); [ "$(uname -s)" != Darwin ] || frameworks=(-framework CoreFoundation)
"${CC:-clang}" -std=gnu11 -Wall -Wextra -Werror -I"$ROOT/pkg/native" "$work/t.c" "$ROOT/pkg/native/watch.c" -lpthread ${frameworks[@]+"${frameworks[@]}"} -o "$work/t"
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
