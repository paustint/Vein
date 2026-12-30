#!/usr/bin/env bash
# Builds dist/Vein.app on a Mac: release build, Info.plist, icon, bundled libpq and its
# libraries, ad-hoc signature. The app runs on this Mac's architecture and macOS version or
# newer; it is not notarised.
#
#   scripts/mac-app.sh             build the app
#   scripts/mac-app.sh --install   ... and copy it to /Applications
#
# VEIN_BUNDLE_ID overrides the bundle identifier. VEIN_BINARY skips the build and bundles
# an executable you built yourself. Written for the bash 3.2 that macOS ships.
set -euo pipefail

VERSION="0.1.0"
BUNDLE_ID="${VEIN_BUNDLE_ID:-app.getvein.Vein}"

die() { echo "mac-app: $*" >&2; exit 1; }

install=0
case "${1:-}" in
    "") ;;
    --install) install=1 ;;
    *) die "usage: scripts/mac-app.sh [--install]" ;;
esac

[ "$(uname -s)" = "Darwin" ] || die "this only runs on macOS"
root=$(cd "$(dirname "$0")/.." && pwd)
for tool in otool install_name_tool codesign iconutil plutil; do
    command -v "$tool" >/dev/null 2>&1 || die "$tool not found (xcode-select --install)"
done
iconset="$root/assets/icon/Vein.iconset"
[ -d "$iconset" ] || die "missing $iconset (scripts/icon.sh)"

dist="$root/dist"
mkdir -p "$dist"
stage=$(mktemp -d "$dist/.staging.XXXXXX")
trap 'rm -rf "$stage"' EXIT

binary="${VEIN_BINARY:-}"
if [ -z "$binary" ]; then
    export PATH="$HOME/.blood/bin:$PATH"
    command -v blood >/dev/null 2>&1 || die "blood not found (see docs/MAC.md)"
    binary="$stage/vein-build"
    (cd "$root" && blood build dbx.main --release -o "$binary")
fi
[ -f "$binary" ] || die "no executable at $binary"

app="$stage/Vein.app"
contents="$app/Contents"
frameworks="$contents/Frameworks"
resources="$contents/Resources"
mkdir -p "$contents/MacOS" "$frameworks" "$resources/Licences"
cp "$binary" "$contents/MacOS/Vein"
chmod 755 "$contents/MacOS/Vein"

# --- Libraries -------------------------------------------------------------------------
# Every library that is not part of macOS is copied into Frameworks and referred to from
# there. The new names are shorter than Homebrew's, so they fit in the existing headers.

deps_of() { # Mach-O file: the libraries it loads, without its own id.
    local own
    own=$(otool -D "$1" | sed -n '2p')
    otool -L "$1" | sed -n 's/^[[:space:]]*\(.*\) (compatibility.*$/\1/p' | while IFS= read -r dep; do
        [ "$dep" = "$own" ] || printf '%s\n' "$dep"
    done
}

rpaths_of() {
    otool -l "$1" | awk '/cmd LC_RPATH/ { want = 1 } want && $1 == "path" { print $2; want = 0 }'
}

# Where a reference made by the file originally at $2 points.
resolve() {
    local ref=$1 from=$2 dir rp candidate
    dir=$(dirname "$from")
    case "$ref" in
        @loader_path/*) candidate="$dir/${ref#@loader_path/}" ;;
        @executable_path/*) candidate="$dir/${ref#@executable_path/}" ;;
        @rpath/*)
            candidate=""
            while IFS= read -r rp; do
                case "$rp" in
                    @loader_path*) rp="$dir${rp#@loader_path}" ;;
                    @executable_path*) rp="$dir${rp#@executable_path}" ;;
                esac
                if [ -f "$rp/${ref#@rpath/}" ]; then candidate="$rp/${ref#@rpath/}"; break; fi
            done <<RPATHS
$(rpaths_of "$from")
RPATHS
            if [ -z "$candidate" ]; then
                for rp in "$dir" /opt/homebrew/lib /usr/local/lib; do
                    if [ -f "$rp/${ref#@rpath/}" ]; then candidate="$rp/${ref#@rpath/}"; break; fi
                done
            fi ;;
        *) candidate="$ref" ;;
    esac
    [ -n "$candidate" ] && [ -f "$candidate" ] || die "cannot find $ref (needed by $from)"
    printf '%s\n' "$candidate"
}

# Work list of "file inside the bundle" / "where it came from"; grows while we walk it.
queue=("$contents/MacOS/Vein")
origin=("$binary")
i=0
while [ "$i" -lt "${#queue[@]}" ]; do
    file=${queue[$i]}
    from=${origin[$i]}
    deps=$(deps_of "$file")
    while IFS= read -r dep; do
        case "$dep" in
            "" | /usr/lib/* | /System/*) continue ;;
        esac
        source=$(resolve "$dep" "$from")
        name=$(basename "$dep")
        if [ ! -f "$frameworks/$name" ]; then
            cp -L "$source" "$frameworks/$name"
            chmod 644 "$frameworks/$name"
            install_name_tool -id "@loader_path/$name" "$frameworks/$name"
            queue[${#queue[@]}]="$frameworks/$name"
            origin[${#origin[@]}]="$source"
        fi
        if [ "$i" -eq 0 ]; then
            install_name_tool -change "$dep" "@loader_path/../Frameworks/$name" "$file"
        else
            install_name_tool -change "$dep" "@loader_path/$name" "$file"
        fi
    done <<DEPS
$deps
DEPS
    i=$((i + 1))
done

# Nothing may still point outside the bundle or the system.
for file in "${queue[@]}"; do
    bad=$(deps_of "$file" | grep -v -e '^/usr/lib/' -e '^/System/' -e '^@loader_path/' || true)
    [ -z "$bad" ] || die "$file still loads: $bad"
done

# --- Resources -------------------------------------------------------------------------
iconutil -c icns "$iconset" -o "$resources/Vein.icns"

# Credits.txt is shown in the About panel. Only what actually ships is credited.
credits="$resources/Credits.txt"
echo "Built with the Blood ui toolkit (MIT, © Anomaly)." > "$credits"
cp "$root/vendor/LICENSE" "$resources/Licences/blood-ui.txt" 2>/dev/null || true

fonts=0
for f in "$root"/assets/fonts/*.ttf "$root"/assets/fonts/*.otf; do
    [ -f "$f" ] || continue
    mkdir -p "$resources/Fonts"
    cp "$f" "$resources/Fonts/"
    fonts=1
done
if [ "$fonts" -eq 1 ]; then
    n=0
    for f in "$root"/assets/fonts/*OFL* "$root"/assets/fonts/*LICENSE*; do
        [ -f "$f" ] || continue
        cp "$f" "$resources/Licences/font-$(basename "$f")"
        n=$((n + 1))
    done
    [ "$n" -gt 0 ] || die "assets/fonts has fonts but no licence file (OFL.txt)"
    echo "Fonts: Inter and JetBrains Mono (SIL Open Font License 1.1)." >> "$credits"
fi

if [ -d "$root/assets/icons" ] || grep -rqi lucide "$root/pkg" --include='*.blood'; then
    n=0
    for f in "$root"/assets/icons/*LICENSE*; do
        [ -f "$f" ] || continue
        cp "$f" "$resources/Licences/icons-$(basename "$f")"
        n=$((n + 1))
    done
    [ "$n" -gt 0 ] || die "Lucide icons are used but assets/icons has no LICENSE file"
    echo "Icons: Lucide (ISC License)." >> "$credits"
fi

if ls "$frameworks"/libpq* >/dev/null 2>&1; then
    libs="libpq (PostgreSQL License)"
    if ls "$frameworks"/libssl* >/dev/null 2>&1; then libs="$libs, OpenSSL (Apache 2.0)"; fi
    if ls "$frameworks"/libkrb5* >/dev/null 2>&1; then libs="$libs, MIT Kerberos"; fi
    echo "Includes $libs." >> "$credits"
    # The licence texts Homebrew installed beside each library.
    k=0
    while [ "$k" -lt "${#origin[@]}" ]; do
        if [ "$k" -gt 0 ]; then
            real=${origin[$k]}
            real=$(cd "$(dirname "$real")" && pwd -P)
            for f in "$real"/../LICENSE* "$real"/../COPYRIGHT* "$real"/../NOTICE*; do
                [ -f "$f" ] || continue
                lib=$(basename "${origin[$k]}")
                cp "$f" "$resources/Licences/${lib%.dylib}-$(basename "$f")"
            done
        fi
        k=$((k + 1))
    done
fi

# --- Info.plist ------------------------------------------------------------------------
minos=$(otool -l "$contents/MacOS/Vein" | awk '$1 == "minos" { print $2; exit }')
[ -n "$minos" ] || minos="14.0"

cat > "$contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>Vein</string>
    <key>CFBundleDisplayName</key><string>Vein</string>
    <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
    <key>CFBundleExecutable</key><string>Vein</string>
    <key>CFBundleIconFile</key><string>Vein</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>LSMinimumSystemVersion</key><string>$minos</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.developer-tools</string>
    <key>NSPrincipalClass</key><string>NSApplication</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>ATSApplicationFontsPath</key><string>Fonts</string>
</dict>
</plist>
PLIST
printf 'APPL????' > "$contents/PkgInfo"
plutil -lint "$contents/Info.plist" >/dev/null || die "Info.plist is invalid"

# --- Signature -------------------------------------------------------------------------
# Rewriting load commands breaks signatures, and Apple silicon refuses unsigned code.
for f in "$frameworks"/*; do
    [ -f "$f" ] || continue
    codesign --force --sign - "$f"
done
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app" || die "signature does not verify"

rm -rf "$dist/Vein.app"
mv "$app" "$dist/Vein.app"
echo "built $dist/Vein.app"

if [ "$install" -eq 1 ]; then
    rm -rf /Applications/Vein.app
    cp -R "$dist/Vein.app" /Applications/Vein.app
    echo "installed /Applications/Vein.app"
fi
