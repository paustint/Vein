#!/usr/bin/env bash
# Tests of scripts/mac-app.sh with stand-ins for the macOS tools, so that they run anywhere.
# A "Mach-O file" here is a text file of lines: dep PATH, rpath PATH, minos V, oldmin V,
# arch NAME.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
T=$(cd "$T" && pwd -P)

mkdir -p "$T/tools" "$T/repo/scripts" "$T/repo/assets/icon/Vein.iconset" "$T/repo/pkg" "$T/repo/vendor" "$T/apps"
cp "$ROOT/scripts/mac-app.sh" "$ROOT/scripts/version.sh" "$T/repo/scripts/"
mkdir -p "$T/repo/pkg/app"
echo 'pub const VERSION: str = "9.8.7"' > "$T/repo/pkg/app/state.blood"
tool() { cat > "$T/tools/$1"; chmod +x "$T/tools/$1"; }
tool uname <<'S'
#!/bin/sh
[ "$1" = -m ] && echo arm64 || echo Darwin
S
tool otool <<'S'
#!/bin/sh
case "$1" in
    -D) echo "$2:" ;;
    -L) echo "$2:"; sed -n 's/^dep \(.*\)/	\1 (compatibility version 1.0.0, current version 1.0.0)/p' "$2" ;;
    -l) awk '$1 == "rpath" { sub(/^rpath /, ""); print "      cmd LC_RPATH\n     path " $0 " (offset 12)" }
             $1 == "minos" { print "      cmd LC_BUILD_VERSION\n    minos " $2 }
             $1 == "oldmin" { print "      cmd LC_VERSION_MIN_MACOSX\n  version " $2 }' "$2" ;;
esac
S
tool install_name_tool <<'S'
#!/bin/sh
for f; do :; done
[ "$1" = -change ] || exit 0
awk -v a="$2" -v b="$3" '$0 == "dep " a { $0 = "dep " b } { print }' "$f" > "$f.tmp" && cat "$f.tmp" > "$f" && rm "$f.tmp"
S
tool lipo <<'S'
#!/bin/sh
sed -n 's/^arch //p' "$2" | tr '\n' ' '
S
tool codesign <<'S'
#!/bin/sh
# CODESIGN_FAIL: verification fails for paths containing it.
[ -n "$CODESIGN_FAIL" ] || exit 0
case "$*" in *--verify*"$CODESIGN_FAIL"*) exit 1 ;; esac
S
tool iconutil <<'S'
#!/bin/sh
for f; do :; done
: > "$f"
S
tool plutil <<'S'
#!/bin/sh
exit 0
S

image() { # file, then its lines
    local f=$1; shift
    mkdir -p "$(dirname "$f")"
    printf '%s\n' "arch arm64" "$@" > "$f"
}
# run LABEL [ENV=..] -- args; output in $T/out
run() { env PATH="$T/tools:$PATH" VEIN_BINARY="$T/build/vein" VEIN_APPLICATIONS="$T/apps" "$@" > "$T/out" 2>&1; }
script="$T/repo/scripts/mac-app.sh"
fail() { echo "mac-app-test: FAIL: $1"; cat "$T/out"; exit 1; }
says() { grep -q -- "$1" "$T/out" || fail "no '$1' in the output"; }

H="$T/brew dir"  # a space, as run paths may have
good() {
    image "$T/build/vein" "minos 14.0" "rpath $H/pq" "dep @rpath/libpq.5.dylib" "dep /usr/lib/libSystem.B.dylib"
    # Loaded through the executable's run path, and relative to the main executable.
    image "$H/pq/libpq.5.dylib" "minos 13.0" "dep @rpath/libssl.dylib" "dep @executable_path/../extra/libk.dylib"
    image "$H/pq/libssl.dylib" "oldmin 15.2"
    image "$T/extra/libk.dylib" "minos 9.0"
}

good
run bash "$script" --install || fail "a good build"
plist="$T/apps/Vein.app/Contents/Info.plist"
for folder in DownloadsFolder DesktopFolder DocumentsFolder RemovableVolumes NetworkVolumes; do
  grep -q "<key>NS${folder}UsageDescription</key><string>Vein " "$plist" || fail "no reason given for the $folder permission"
done
grep -q '<key>CFBundleShortVersionString</key><string>9.8.7</string>' "$plist" || fail "the version is not app.VERSION"
grep -q '<key>LSMinimumSystemVersion</key><string>15.2</string>' "$plist" || fail "minimum version is not the newest asked for"
for lib in libpq.5.dylib libssl.dylib libk.dylib; do
    [ -f "$T/apps/Vein.app/Contents/Frameworks/$lib" ] || fail "$lib not bundled"
done

echo keep > "$T/apps/Vein.app/marker"
if run CODESIGN_FAIL="$T/apps" bash "$script" --install; then fail "a bad copy was installed"; fi
says "untouched"
[ -f "$T/apps/Vein.app/marker" ] || fail "a failed install removed the old app"
[ "$(ls -A "$T/apps")" = Vein.app ] || fail "a failed install left files behind"
run bash "$script" --install || fail "reinstall"
[ ! -f "$T/apps/Vein.app/marker" ] && [ "$(ls -A "$T/apps")" = Vein.app ] || fail "reinstall did not replace the app"

good; image "$H/pq/libssl.dylib" "minos 14.0" "dep @rpath/libgone.dylib"
if run bash "$script"; then fail "a missing library"; fi
says "cannot find @rpath/libgone.dylib"

good; image "$T/other/libssl.dylib" "minos 14.0"
image "$T/extra/libk.dylib" "minos 14.0" "dep $T/other/libssl.dylib"
if run bash "$script"; then fail "two libraries of one name"; fi
says "two libraries are called libssl.dylib"

good; printf 'arch x86_64\nminos 14.0\n' > "$T/extra/libk.dylib"
if run bash "$script"; then fail "wrong architecture"; fi
says "no arm64 code"

good; image "$T/extra/libk.dylib"
if run bash "$script"; then fail "no version"; fi
says "cannot tell which macOS"

echo "mac-app: ok"
