#!/usr/bin/env bash
# Start time and peak memory of the built release app on Linux (software Vulkan, one window).
# usage: pkg/perf/app-footprint.sh   (needs scripts/pg-test.sh start and seed-big)
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
# The render toolchain lives in the repository root, which may be above a work copy.
TOOLS="$ROOT"
while [ ! -d "$TOOLS/.local/linux-render" ] && [ "$TOOLS" != / ]; do TOOLS="$(dirname "$TOOLS")"; done
CC_WRAPPER="$TOOLS/.local/linux-render/root/usr/bin/wgpu-clang"
[ -x "$CC_WRAPPER" ] || { echo "run scripts/setup-linux-render.sh first" >&2; exit 1; }
export PATH="$HOME/.blood/bin:$PATH" VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
(cd "$ROOT/pkg/dbx" && BLOOD_CC="$CC_WRAPPER" blood build dbx.main --release -o "$tmp/app") >&2

run() { # label, then environment assignments
  local label="$1"; shift
  for _ in 1 2 3 4 5; do
    rm -rf "$tmp/home" "$tmp/out.png"
    env DBX_HOME="$tmp/home" "$@" /usr/bin/time -o "$tmp/time" -f "%e %M" \
      "$tmp/app" --headless-render "$tmp/out.png" --frames 2 >/dev/null 2>&1
    [ -s "$tmp/out.png" ] || { echo "$label: nothing was rendered" >&2; exit 1; }
    cat "$tmp/time"
  done | sort -n | awk -v l="$label" '{t[NR]=$1; m[NR]=$2} END {printf "%s: median %.2f s wall, peak RSS %.0f MB (5 runs)\n", l, t[3], m[3]/1024}'
}

run "start to connection form"
run "start, connect, open a 300-row table" \
  DBX_URL=postgres://postgres:testpw@127.0.0.1:54329/bigcat DBX_TABLE=tenant_001.t01
