#!/usr/bin/env bash
# Builds dist/vein_VERSION_ARCH.deb and dist/vein-VERSION-linux-ARCH.tar.gz, each with a
# .sha256. Run scripts/linux-deps.sh first. The result needs Ubuntu 24.04's glibc or newer.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
die() { echo "linux-package: $*" >&2; exit 1; }
[ "$(uname -s)" = Linux ] || die "this only runs on Linux"
case "$(uname -m)" in
  x86_64) arch=amd64 ;;
  aarch64) arch=arm64 ;;
  *) die "no build for $(uname -m)" ;;
esac
for tool in patchelf dpkg-deb; do command -v "$tool" >/dev/null || die "$tool not found (scripts/linux-deps.sh)"; done
export PATH="$HOME/.blood/bin:$PATH"
version=$("$root/scripts/version.sh")
wgpu=/usr/local/lib/libwgpu_native.so
[ -f "$wgpu" ] || die "$wgpu is missing (scripts/linux-deps.sh)"

dist="$root/dist"; mkdir -p "$dist"
work=$(mktemp -d "$dist/.linux.XXXXXX"); trap 'rm -rf "$work"' EXIT
binary="$work/vein-build"
(cd "$root" && BLOOD_CC="${BLOOD_CC:-clang-19}" blood build dbx.main --release -o "$binary")

# The same files for both packages: /usr/lib/vein holds the program and the library that
# the distribution does not have.
tree="$work/tree"; lib="$tree/usr/lib/vein"
install -D -m 755 "$binary" "$lib/vein"
install -D -m 644 "$wgpu" "$lib/libwgpu_native.so"
patchelf --set-rpath '$ORIGIN' "$lib/vein"
mkdir -p "$tree/usr/bin"; ln -s ../lib/vein/vein "$tree/usr/bin/vein"
install -D -m 644 "$root/packaging/linux/vein.desktop" "$tree/usr/share/applications/vein.desktop"
install -D -m 644 "$root/assets/icon/Vein.iconset/icon_256x256.png" "$tree/usr/share/icons/hicolor/256x256/apps/vein.png"
install -D -m 644 "$root/assets/icon/Vein.iconset/icon_512x512.png" "$tree/usr/share/icons/hicolor/512x512/apps/vein.png"
install -D -m 644 "$root/vendor/LICENSE" "$tree/usr/share/doc/vein/blood-ui.txt"
install -D -m 644 "$root/pkg/theme/LUCIDE-LICENSE" "$tree/usr/share/doc/vein/icons-LUCIDE-LICENSE"

tar -C "$tree" --owner=0 --group=0 -czf "$dist/vein-$version-linux-$arch.tar.gz" usr

mkdir "$tree/DEBIAN"
cat > "$tree/DEBIAN/control" <<CONTROL
Package: vein
Version: $version
Architecture: $arch
Maintainer: Austin Turner <noreply@github.com>
Depends: libc6 (>= 2.39), libpq5, libvulkan1, libwayland-client0, libxkbcommon0, libxcb1, libxcb-randr0, libfreetype6, libharfbuzz0b, libfontconfig1, libdbus-1-3
Recommends: mesa-vulkan-drivers, fonts-dejavu-core, postgresql-client, openssh-client
Section: database
Priority: optional
Homepage: https://github.com/paustint/Vein
Description: PostgreSQL client
 A PostgreSQL client that reads the catalog as you browse it.
CONTROL
deb="$dist/vein_${version}_$arch.deb"
dpkg-deb --build --root-owner-group "$tree" "$deb" >/dev/null
(cd "$dist" && for f in "$(basename "$deb")" "vein-$version-linux-$arch.tar.gz"; do sha256sum "$f" > "$f.sha256"; done)
echo "built $deb and vein-$version-linux-$arch.tar.gz"
