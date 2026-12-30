#!/usr/bin/env bash
# Rebuilds vendor/ from a Blood source checkout and re-applies Vein's patches.
#   scripts/vendor-ui.sh /path/to/blood     (a checkout of the tag the workspace pins)
set -euo pipefail

src=${1:?usage: scripts/vendor-ui.sh /path/to/blood-checkout}
root=$(cd "$(dirname "$0")/.." && pwd)
[ -f "$src/pkg/ui/package.blood" ] || { echo "no pkg/ui under $src" >&2; exit 1; }

new=$(mktemp -d)
trap 'rm -rf "$new"' EXIT

# All eight `ui*` packages must be vendored together.
for pkg in ui ui/app ui/desktop ui/authority ui/doc ui/handoff ui/render_plan ui/tokens; do
    name=${pkg//\//_}
    cp -R "$src/pkg/$pkg" "$new/$name"
    chmod -R u+w "$new/$name"
    # Nested packages are copied on their own or not wanted (examples, web, ...).
    find "$new/$name" -mindepth 2 -name package.blood -print | while read -r m; do rm -rf "$(dirname "$m")"; done
    find "$new/$name" -name '*_tests.blood' -delete
done

# Non-`ui` dependencies still come from the toolchain.
for m in "$new"/*/package.blood; do
    sed -E 's/Dep \{ name: "(abi|color|gpu|motion|verify)" \}/Dep { name: "\1", source: .Blood }/g' "$m" > "$m.tmp"
    mv "$m.tmp" "$m"
done

for p in "$root"/vendor/patches/*.patch; do
    patch -d "$new" -p1 --no-backup-if-mismatch < "$p"
done

cp "$src/LICENSE" "$new/LICENSE"
cp -R "$root/vendor/patches" "$new/patches"
cp "$root/vendor/README.md" "$new/README.md"
rm -rf "$root/vendor"
mv "$new" "$root/vendor"
trap - EXIT
chmod 755 "$root/vendor"
echo "vendor/ rebuilt. Now: rm package.lock && blood pkg lock && blood check"
