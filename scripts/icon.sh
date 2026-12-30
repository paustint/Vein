#!/usr/bin/env bash
# Renders docs/art/icon*.svg (from scripts/art.py) into the PNGs committed under
# assets/icon/Vein.iconset, which scripts/mac-app.sh turns into Vein.icns. Needs rsvg-convert;
# set RSVG to point at one.
set -euo pipefail

root=$(cd "$(dirname "$0")/.." && pwd)
rsvg=${RSVG:-rsvg-convert}
out="$root/assets/icon/Vein.iconset"
mkdir -p "$out"

render() { # pixels, name
    local art="$root/docs/art/icon.svg"
    [ "$1" -gt 64 ] || art="$root/docs/art/icon-small.svg"
    "$rsvg" -w "$1" -h "$1" "$art" -o "$out/icon_$2.png"
}

for size in 16 32 128 256 512; do
    render "$size" "${size}x${size}"
    render "$((size * 2))" "${size}x${size}@2x"
done
echo "wrote $out"
