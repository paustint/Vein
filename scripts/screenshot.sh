#!/usr/bin/env bash
# Render a Blood `ui` app to a PNG with software Vulkan (no display needed).
# usage: scripts/screenshot.sh <package.main> <out.png> [frames]
set -euo pipefail
[ $# -ge 2 ] || { echo "usage: $0 <package.main> <out.png> [frames]" >&2; exit 2; }
ENTRY="$1"; OUT="$(realpath -m "$2")"; FRAMES="${3:-2}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CC_WRAPPER="$ROOT/.local/linux-render/root/usr/bin/wgpu-clang"
[ -x "$CC_WRAPPER" ] || "$ROOT/scripts/setup-linux-render.sh" >&2
export PATH="$HOME/.blood/bin:$PATH"

# Build from the directory of the package that owns the entry, else the workspace root.
pkg="${ENTRY%.*}"; dir="$ROOT"
for manifest in "$ROOT"/{pkg,poc,apps}/*/package.blood; do
  if [ -f "$manifest" ] && grep -Eq "^[[:space:]]*(name: \"${pkg//./\\.}\"|entry: \"${ENTRY//./\\.}\")" "$manifest"; then
    dir="$(dirname "$manifest")"; break
  fi
done

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
(cd "$dir" && BLOOD_CC="$CC_WRAPPER" blood build "$ENTRY" -o "$tmp/app") >&2
rm -f "$OUT"; mkdir -p "$(dirname "$OUT")"
VK_DRIVER_FILES=/usr/share/vulkan/icd.d/lvp_icd.json \
  timeout 120 "$tmp/app" --headless-render "$OUT" --frames "$FRAMES" >&2
[ -s "$OUT" ] || { echo "no PNG was written to $OUT" >&2; exit 1; }
echo "$OUT"
