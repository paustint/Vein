#!/usr/bin/env bash
# What building Vein for Linux needs, on Ubuntu 24.04: compiler, headers and wgpu-native.
# Installs into the system, so it is meant for CI and throwaway containers.
set -euo pipefail
WGPU_VERSION=v29.0.1.1
case "$(uname -m)" in
  x86_64) arch=x86_64; sum=95a4d90c071005a98d03eab348beaa6b07e16eb00d1dcdb9f8348f75eb97ec5a ;;
  aarch64) arch=aarch64; sum=015fcdf1dbae82e614a783cc38017e5399ae0927a889fe9b69c9b664bc61b47a ;;
  *) echo "linux-deps: no build for $(uname -m)" >&2; exit 1 ;;
esac
as_root() { if [ "$(id -u)" = 0 ]; then "$@"; else sudo "$@"; fi; }
as_root apt-get update -q
as_root env DEBIAN_FRONTEND=noninteractive apt-get install -qy --no-install-recommends \
  ca-certificates curl unzip clang-19 patchelf libpq-dev libwayland-dev libxkbcommon-dev libxcb1-dev \
  libxcb-randr0-dev libxcb-render0-dev libfreetype-dev libharfbuzz-dev libfontconfig-dev libdbus-1-dev
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
curl -fsSL --retry 3 --proto '=https' -o "$tmp/wgpu.zip" \
  "https://github.com/gfx-rs/wgpu-native/releases/download/$WGPU_VERSION/wgpu-linux-$arch-release.zip"
echo "$sum  $tmp/wgpu.zip" | sha256sum -c --quiet -
unzip -q "$tmp/wgpu.zip" -d "$tmp/wgpu"
as_root mkdir -p /usr/local/include/webgpu /usr/local/lib
as_root cp "$tmp"/wgpu/include/webgpu/*.h /usr/local/include/webgpu/
as_root cp "$tmp/wgpu/lib/libwgpu_native.so" /usr/local/lib/
as_root ldconfig
