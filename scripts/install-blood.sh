#!/usr/bin/env bash
# Installs the Blood toolchain that workspace.blood pins into ~/.blood, for CI and new machines.
# The archive must match scripts/blood.sha256; update both files together.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
version=$(sed -n 's/^ *toolchain: "\([0-9.]*\)".*/\1/p' "$ROOT/workspace.blood")
[ -n "$version" ] || { echo "install-blood: no toolchain version in workspace.blood" >&2; exit 1; }
case "$(uname -sm)" in
  "Darwin arm64") host=macos-arm64 ;;
  "Linux x86_64") host=linux-x86_64 ;;
  "Linux aarch64") host=linux-arm64 ;;
  *) echo "install-blood: no Blood toolchain for $(uname -sm)" >&2; exit 1 ;;
esac
name="blood-$version-$host.tar.gz"
want=$(awk -v n="$name" '$2 == n { print $1 }' "$ROOT/scripts/blood.sha256")
[ -n "$want" ] || { echo "install-blood: $name is not in scripts/blood.sha256" >&2; exit 1; }

home="$HOME/.blood"; dir="$home/toolchains/v$version"
if [ "$(cat "$dir/.archive-sha256" 2>/dev/null)" != "$want" ]; then
  [ ! -e "$dir" ] || { echo "install-blood: $dir exists and is not $name; move it away first" >&2; exit 1; }
  mkdir -p "$home/toolchains"
  work=$(mktemp -d "$home/toolchains/.new.XXXXXX"); trap 'rm -rf "$work"' EXIT
  curl -fsSL --retry 3 --proto '=https' -o "$work/$name" \
    "https://github.com/anomalyco/blood/releases/download/v$version/$name"
  echo "$want  $work/$name" | shasum -a 256 -c - >/dev/null || { echo "install-blood: checksum mismatch for $name" >&2; exit 1; }
  mkdir "$work/out"; tar -xzf "$work/$name" -C "$work/out"
  # The archive may hold the files directly or in one folder.
  top=$(dirname "$(find "$work/out" -maxdepth 2 -type f -name blood | head -n 1)")
  [ -x "$top/blood" ] || { echo "install-blood: no blood executable in $name" >&2; exit 1; }
  echo anomalyco/blood > "$top/.source-repo"; echo "$want" > "$top/.archive-sha256"
  mv "$top" "$dir"
fi
mkdir -p "$home/bin"
if [ ! -e "$home/default" ]; then ln -s "toolchains/v$version" "$home/default"; fi
for b in blood blood-dev; do [ -e "$home/bin/$b" ] || ln -s "../default/$b" "$home/bin/$b"; done
active=$(cd / && "$home/bin/blood" --version)
case "$active" in
  "blood $version "*) echo "$active" ;;
  # Other projects may rely on it: not ours to switch.
  *) echo "install-blood: installed $version, but ~/.blood/default selects $active. To switch: ln -sfn toolchains/v$version ~/.blood/default" >&2; exit 1 ;;
esac
