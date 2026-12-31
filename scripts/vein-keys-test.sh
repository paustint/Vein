#!/usr/bin/env bash
# Tests vendor/ui/mac/vein_keys.h: which chords go to macOS. Needs only a C compiler.
# Every Command shortcut bound in pkg/app is read from the source and must stay with the app.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
python3 -I - "$ROOT" > "$work/bound.inc" <<'P'
import pathlib, re, sys
seen = set()
for f in sorted(pathlib.Path(sys.argv[1], "pkg/app").glob("*.blood")):
    for ch, mods in re.findall(r"\.Char \{ ch: '(\\?.)' \},\s*(?:ui\.Mods \{([^}]*)\}|\w+)", f.read_text()):
        seen.add((ch, "VEIN_CMD" + ("|VEIN_SHIFT" if "shift: true" in mods else "")))
# As the key types it with Command alone, which is what is looked at first.
bare = {"{": "[", "}": "]"}
for ch, mods in sorted(seen): print("{ '%s', %s }," % (bare.get(ch, ch.lower()), mods))
P
[ "$(wc -l < "$work/bound.inc")" -ge 25 ] || { echo "found only $(wc -l < "$work/bound.inc") shortcuts in pkg/app" >&2; exit 1; }
cat > "$work/t.c" <<'C'
#include "vein_keys.h"
#include <stdio.h>
static int bad;
static void is(const char *what, uint32_t m, uint32_t kc, uint32_t ch, uint32_t sh, VeinKeyOwner want) {
    if (vein_key_owner(m, kc, ch, sh) != want) { printf("wrong owner: %s\n", what); bad = 1; }
}
int main(void) {
    const uint32_t C = VEIN_CMD, S = VEIN_SHIFT, X = VEIN_CTRL, O = VEIN_OPT;
    is("cmd-`", C, 50, '`', '`', VEIN_KEY_NEXT_WINDOW);
    is("cmd-shift-`", C|S, 50, '`', '~', VEIN_KEY_PREV_WINDOW);
    is("cmd-` where ISO keyboards have it", C, 10, '`', '`', VEIN_KEY_NEXT_WINDOW);
    is("a German keyboard's key in that place", C, 50, '<', '<', VEIN_KEY_NEXT_WINDOW);
    is("a layout with a letter in that place", C, 50, 'x', 'x', VEIN_KEY_APP);
    is("a layout with a backslash in that place", C, 50, '\\', '\\', VEIN_KEY_APP);
    is("ctrl-cmd-Q", C|X, 12, 'q', 'q', VEIN_KEY_SYSTEM);
    is("ctrl-cmd-F", C|X, 3, 'f', 'f', VEIN_KEY_SYSTEM);
    is("ctrl-cmd-space", C|X, 49, ' ', ' ', VEIN_KEY_SYSTEM);
    is("opt-cmd-H", C|O, 4, 'h', 'h', VEIN_KEY_SYSTEM);
    is("opt-cmd-D", C|O, 2, 'd', 'd', VEIN_KEY_SYSTEM);
    is("shift-cmd-Q", C|S, 12, 'q', 'Q', VEIN_KEY_SYSTEM);
    is("opt-shift-cmd-Q", C|S|O, 12, 'q', 'Q', VEIN_KEY_SYSTEM);
    is("cmd-?", C|S, 44, '/', '?', VEIN_KEY_SYSTEM);
    is("ctrl-F2", X, 120, 0xF705, 0xF705, VEIN_KEY_SYSTEM);
    is("cmd-F5", C, 96, 0xF708, 0xF708, VEIN_KEY_SYSTEM);
    is("F5", 0, 96, 0xF708, 0xF708, VEIN_KEY_APP);
    is("opt-cmd-left", C|O, 123, 0xF702, 0xF702, VEIN_KEY_APP);
    is("ctrl-cmd-return", C|X, 36, '\r', '\r', VEIN_KEY_APP);
    is("a letter", 0, 12, 'q', 'q', VEIN_KEY_APP);
    is("ctrl-A", X, 0, 'a', 'a', VEIN_KEY_APP);
    is("opt-`, a dead key", O, 50, '`', '`', VEIN_KEY_APP);
    struct { uint32_t ch, m; } bound[] = {
#include "bound.inc"
    };
    int n = (int)(sizeof bound / sizeof *bound);
    // On whatever key it is typed, the one beside 1 included.
    for (int i = 0; i < n; i++) for (int k = 0; k < 2; k++)
        if (vein_key_owner(bound[i].m, k ? VEIN_KC_GRAVE : 0, bound[i].ch, bound[i].ch) != VEIN_KEY_APP) {
            printf("the app binds '%c', and macOS would get it\n", (char)bound[i].ch); bad = 1;
        }
    if (!bad) printf("ok: %d of the app's shortcuts stay with it\n", n);
    return bad;
}
C
"${CC:-clang}" -std=c11 -Wall -Wextra -Werror -I"$ROOT/vendor/ui/mac" -I"$work" "$work/t.c" -o "$work/t"
"$work/t"
