#!/usr/bin/env bash
# Writes a version into app.VERSION, for a release build. The repository keeps 0.0.0.
# usage: set-version.sh X.Y.Z
set -euo pipefail
cd "$(dirname "$0")/.."
[[ "${1:-}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "usage: set-version.sh X.Y.Z" >&2; exit 2; }
file=pkg/app/state.blood
sed "s/^pub const VERSION: str = \".*\"\$/pub const VERSION: str = \"$1\"/" "$file" > "$file.new"
mv "$file.new" "$file"
[ "$(scripts/version.sh)" = "$1" ] || { echo "set-version: no VERSION line in $file" >&2; exit 1; }
