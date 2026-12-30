#!/usr/bin/env bash
# Everything needed to render a Blood `ui` app to PNG on headless Ubuntu 24.04, without sudo.
# Writes only under .local/linux-render/. Safe to re-run.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIR="$ROOT/.local/linux-render"

WGPU_VERSION=v29.0.1.1
# Digest published by GitHub for the release asset.
WGPU_SHA256=95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a
# Headers (the matching runtime libraries are expected to be installed) and a private Clang.
DEV_PACKAGES=(libwayland-dev libxkbcommon-dev libxcb1-dev libxcb-randr0-dev libxcb-render0-dev
              libfreetype-dev libharfbuzz-dev libfontconfig-dev libdbus-1-dev
              # Clang 19: `ui` needs `#embed`, which Ubuntu's default clang 18 lacks.
              clang-19 libclang-cpp19 libclang1-19 libllvm19 libclang-common-19-dev llvm-19-linker-tools)
LIBS=(wayland-client xkbcommon xcb xcb-randr freetype harfbuzz fontconfig dbus-1)
SYSLIB=/usr/lib/x86_64-linux-gnu

[ "$(uname -m)" = x86_64 ] || { echo "only x86_64 is supported" >&2; exit 1; }
[ -e "$SYSLIB/libvulkan.so.1" ] || { echo "missing system Vulkan loader (libvulkan1)" >&2; exit 1; }
[ -e /usr/share/vulkan/icd.d/lvp_icd.json ] || { echo "missing software Vulkan driver (mesa-vulkan-drivers)" >&2; exit 1; }
mkdir -p "$DIR/lib"

# -- dev headers and clang -----------------------------------------------------
STAMP="$DIR/headers.stamp"
if [ "$(cat "$STAMP" 2>/dev/null)" != "${DEV_PACKAGES[*]}" ]; then
  tmp="$(mktemp -d "$DIR/debs.XXXXXX")"
  trap 'rm -rf "$tmp"' EXIT
  (cd "$tmp" && apt-get download -q "${DEV_PACKAGES[@]}")
  rm -rf "$DIR/root"; mkdir "$DIR/root"
  for deb in "$tmp"/*.deb; do
    name="$(dpkg-deb -f "$deb" Package)"; version="$(dpkg-deb -f "$deb" Version)"
    want="$(apt-cache show "$name=$version" | awk '/^SHA256:/ && !seen++ {print $2}')"
    echo "$want  $deb" | sha256sum -c --quiet - || { echo "checksum mismatch: $name" >&2; exit 1; }
    dpkg-deb -x "$deb" "$DIR/root"
  done
  rm -rf "$tmp"; trap - EXIT
  echo "${DEV_PACKAGES[*]}" > "$STAMP"
fi

# Unversioned .so links so the linker can find the system runtime libraries.
for lib in "${LIBS[@]}"; do
  real="$(ls "$SYSLIB/lib$lib.so."* 2>/dev/null | head -1)"
  [ -n "$real" ] || { echo "missing system library lib$lib" >&2; exit 1; }
  ln -sfn "$real" "$DIR/lib/lib$lib.so"
done

# -- wgpu-native ---------------------------------------------------------------
if [ "$(cat "$DIR/wgpu.stamp" 2>/dev/null)" != "$WGPU_VERSION" ]; then
  tmp="$(mktemp -d "$DIR/wgpu-dl.XXXXXX")"
  trap 'rm -rf "$tmp"' EXIT
  curl -fsSL -o "$tmp/wgpu.zip" \
    "https://github.com/gfx-rs/wgpu-native/releases/download/$WGPU_VERSION/wgpu-linux-x86_64-release.zip"
  echo "$WGPU_SHA256  $tmp/wgpu.zip" | sha256sum -c --quiet -
  rm -rf "$DIR/wgpu"; mkdir "$DIR/wgpu"
  python3 -I -m zipfile -e "$tmp/wgpu.zip" "$DIR/wgpu"
  rm -rf "$tmp"; trap - EXIT
  echo "$WGPU_VERSION" > "$DIR/wgpu.stamp"
fi

# -- compiler wrapper (BLOOD_CC) -----------------------------------------------
# Blood refuses external packages (`ui`) that include headers from outside the package or the
# system roots. PREFIX/include counts as a system root when the compiler is PREFIX/bin/<cc>,
# so the wrapper lives next to the extracted headers and every header is placed under include/.
r="$DIR/root/usr"
mkdir -p "$r/bin"
# Clang's builtin headers must also resolve under PREFIX/lib/clang.
res="$r/lib/llvm-19/lib/clang/19"
if [ ! -L "$res" ]; then
  rm -rf "$r/lib/clang" && mkdir -p "$r/lib/clang"
  mv "$res" "$r/lib/clang/19" && ln -s ../../../clang/19 "$res"
fi
cp -r "$DIR/wgpu/include/." "$r/include/"
cp "$r/lib/x86_64-linux-gnu/dbus-1.0/include/dbus/dbus-arch-deps.h" "$r/include/dbus-1.0/dbus/"
# The name must end in "clang" without a suffix so Blood treats it as Clang.
# Compiler probes (`-v [--target=..]`) must pass through unchanged.
cat > "$r/bin/wgpu-clang" <<EOF
#!/bin/sh
export LD_LIBRARY_PATH="$r/lib/llvm-19/lib:$r/lib/x86_64-linux-gnu"
if [ "\$1" = -v ]; then exec "$r/lib/llvm-19/bin/clang" "\$@"; fi
exec "$r/lib/llvm-19/bin/clang" -Wno-unused-command-line-argument -DUI_LINUX_HAS_WGPU=1 \\
  -isystem "$r/include" -isystem "$r/include/freetype2" \\
  -isystem "$r/include/x86_64-linux-gnu/freetype2" -isystem "$r/include/harfbuzz" \\
  -isystem "$r/include/dbus-1.0" -isystem "$r/include/x86_64-linux-gnu" \\
  -L"$DIR/wgpu/lib" -L"$DIR/lib" -Wl,-rpath,"$DIR/wgpu/lib" "\$@"
EOF
chmod +x "$r/bin/wgpu-clang"
echo "linux render toolchain ready: BLOOD_CC=$r/bin/wgpu-clang"
