#!/usr/bin/env bash
# Builds dist/Vein.app on a Mac: release build, Info.plist, icon, bundled libpq and its
# libraries and a signature. The app runs on this Mac's architecture and macOS version or newer.
# The signature is ad hoc unless VEIN_SIGN_IDENTITY names a Developer ID; scripts/mac-dmg.sh notarises.
#
#   scripts/mac-app.sh             build the app
#   scripts/mac-app.sh --install   ... and copy it to /Applications
#
# VEIN_BUNDLE_ID overrides the bundle identifier. VEIN_BINARY skips the build and bundles
# an executable you built yourself. VEIN_APPLICATIONS overrides where --install copies. Written for the bash 3.2 that macOS ships.
set -euo pipefail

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
VERSION=$("$root/scripts/version.sh")
for tool in otool install_name_tool codesign iconutil plutil; do
    command -v "$tool" >/dev/null 2>&1 || die "$tool not found (xcode-select --install)"
done
iconset="$root/assets/icon/Vein.iconset"
[ -d "$iconset" ] || die "missing $iconset (scripts/icon.sh)"

# --- The libpq the build will link -----------------------------------------------------
# The linker looks in Homebrew's shared lib directory, but its libpq is keg-only and
# another PostgreSQL may own that name. Check before building, not after.
check_libpq() {
    command -v brew >/dev/null 2>&1 || { echo "mac-app: no brew, not checking which libpq is linked" >&2; return 0; }
    local prefix keg shared
    prefix=$(brew --prefix) || die "brew --prefix failed"
    keg=$(brew --prefix libpq) || die "brew --prefix libpq failed"
    [ -f "$keg/include/libpq-fe.h" ] && [ -f "$keg/lib/libpq.dylib" ] || die "libpq is not installed (brew install libpq)"
    shared="$prefix/lib/libpq.dylib"
    [ -f "$shared" ] || die "$shared is missing (brew link --force libpq)"
    [ "$shared" -ef "$keg/lib/libpq.dylib" ] ||
        die "$shared is not Homebrew's libpq; unlink whatever owns it, then: brew link --force libpq"
    if [ "$(uname -m)" = "arm64" ]; then
        case " $(lipo -archs "$shared") " in
            *" arm64 "*) ;;
            *) die "$shared has no arm64 code (use the Homebrew in /opt/homebrew)" ;;
        esac
    fi
}

dist="$root/dist"
mkdir -p "$dist"
stage=$(mktemp -d "$dist/.staging.XXXXXX")
trap 'rm -rf "$stage"' EXIT

binary="${VEIN_BINARY:-}"
if [ -z "$binary" ]; then
    export PATH="$HOME/.blood/bin:$PATH"
    command -v blood >/dev/null 2>&1 || die "blood not found (see docs/MAC.md)"
    check_libpq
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
    local own listing
    own=$(otool -D "$1") || die "otool cannot read $1"
    own=$(printf '%s\n' "$own" | sed -n '2p')
    listing=$(otool -L "$1") || die "otool cannot read $1"
    printf '%s\n' "$listing" | sed -n 's/^[[:space:]]*\(.*\) (compatibility.*$/\1/p' | while IFS= read -r dep; do
        [ "$dep" = "$own" ] || printf '%s\n' "$dep"
    done
}

# Where the run path, loader path or executable path reference $1 starts from, for the
# image originally at $2. dyld keeps @executable_path the main executable's directory.
expand() {
    local dir
    dir=$(dirname "$2")
    case "$1" in
        @loader_path*) printf '%s\n' "$dir${1#@loader_path}" ;;
        @executable_path*) printf '%s\n' "$exec_dir${1#@executable_path}" ;;
        *) printf '%s\n' "$1" ;;
    esac
}

# The run paths the image at $1 declares, expanded, one a line.
rpaths_of() {
    local commands
    commands=$(otool -l "$1") || die "otool cannot read $1"
    printf '%s\n' "$commands" |
        awk '/cmd LC_RPATH/ { want = 1 } want && $1 == "path" { sub(/^[[:space:]]*path /, ""); sub(/ \(offset [0-9]+\)$/, ""); print; want = 0 }' |
        while IFS= read -r rp; do expand "$rp" "$1"; done
}

# Where a reference made by the file originally at $2 points; $3 is its run path list.
resolve() {
    local ref=$1 from=$2 rp candidate=""
    case "$ref" in
        @loader_path/* | @executable_path/*) candidate=$(expand "$ref" "$from") ;;
        @rpath/*)
            while IFS= read -r rp; do
                if [ -n "$rp" ] && [ -f "$rp/${ref#@rpath/}" ]; then candidate="$rp/${ref#@rpath/}"; break; fi
            done <<RPATHS
$3
RPATHS
            ;;
        /*) candidate="$ref" ;;
    esac
    [ -n "$candidate" ] && [ -f "$candidate" ] || die "cannot find $ref (needed by $from)"
    printf '%s\n' "$candidate"
}

rename() { # install_name_tool, with the image named when the new path does not fit.
    install_name_tool "$@" || die "cannot rewrite ${!#}: if there is no room for the longer path, it has to be relinked with -headerpad_max_install_names"
}

exec_dir=$(cd "$(dirname "$binary")" && pwd -P)
binary="$exec_dir/$(basename "$binary")"

# Work list of "file inside the bundle" / "where it came from" / "run paths of the images
# that loaded it, its own first"; grows while we walk it.
queue=("$contents/MacOS/Vein")
origin=("$binary")
inherited=("")
i=0
while [ "$i" -lt "${#queue[@]}" ]; do
    file=${queue[$i]}
    from=${origin[$i]}
    own_paths=$(rpaths_of "$from")
    paths="$own_paths
${inherited[$i]}"
    deps=$(deps_of "$file")
    while IFS= read -r dep; do
        case "$dep" in
            "" | /usr/lib/* | /System/*) continue ;;
        esac
        source=$(resolve "$dep" "$from" "$paths")
        name=$(basename "$dep")
        if [ ! -f "$frameworks/$name" ]; then
            cp -L "$source" "$frameworks/$name"
            chmod 644 "$frameworks/$name"
            rename -id "@loader_path/$name" "$frameworks/$name"
            queue[${#queue[@]}]="$frameworks/$name"
            origin[${#origin[@]}]="$source"
            inherited[${#inherited[@]}]="$paths"
        else
            # One file per name in Frameworks: two libraries may not share it.
            k=1
            while [ "$k" -lt "${#queue[@]}" ] && [ "${queue[$k]}" != "$frameworks/$name" ]; do k=$((k + 1)); done
            [ "$source" -ef "${origin[$k]}" ] || die "two libraries are called $name: ${origin[$k]} and $source"
        fi
        if [ "$i" -eq 0 ]; then
            rename -change "$dep" "@loader_path/../Frameworks/$name" "$file"
        else
            rename -change "$dep" "@loader_path/$name" "$file"
        fi
    done <<DEPS
$deps
DEPS
    i=$((i + 1))
done

# Every load must now be a system one or an existing file inside the bundle, built for
# what the executable is built for.
inside=$(cd "$app" && pwd -P)
archs=$(lipo -archs "$contents/MacOS/Vein") || die "lipo cannot read $binary"
for file in "${queue[@]}"; do
    deps=$(deps_of "$file")
    while IFS= read -r dep; do
        case "$dep" in
            "" | /usr/lib/* | /System/*) continue ;;
            @loader_path/*) target="$(dirname "$file")/${dep#@loader_path/}" ;;
            *) die "$file still loads $dep" ;;
        esac
        [ -f "$target" ] || die "$file loads $dep, which is not in the bundle"
        case "$(cd "$(dirname "$target")" && pwd -P)/" in
            "$inside"/*) ;;
            *) die "$file loads $dep, which is outside the bundle" ;;
        esac
    done <<DEPS
$deps
DEPS
    have=$(lipo -archs "$file") || die "lipo cannot read $file"
    for arch in $archs; do
        case " $have " in
            *" $arch "*) ;;
            *) die "$(basename "$file") has no $arch code" ;;
        esac
    done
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

if grep -rqi lucide "$root/pkg" --include='*.blood'; then
    licence="$root/pkg/theme/LUCIDE-LICENSE"
    [ -f "$licence" ] || die "Lucide icons are used but pkg/theme/LUCIDE-LICENSE is missing"
    cp "$licence" "$resources/Licences/icons-LUCIDE-LICENSE"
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
            # The library itself may be a link into the keg that holds the licence.
            hops=0
            while [ -L "$real" ] && [ "$hops" -lt 16 ]; do
                to=$(readlink "$real")
                case "$to" in /*) real=$to ;; *) real="$(dirname "$real")/$to" ;; esac
                hops=$((hops + 1))
            done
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
# The newest macOS that the executable or any bundled library asks for. awk reads all of
# otool's output: leaving early would fail the pipeline.
minos=""
for file in "${queue[@]}"; do
    commands=$(otool -l "$file") || die "otool cannot read $file"
    needs=$(printf '%s\n' "$commands" | awk '
        $1 == "cmd" { cmd = $2 }
        cmd == "LC_BUILD_VERSION" && $1 == "minos" { print $2 }
        cmd == "LC_VERSION_MIN_MACOSX" && $1 == "version" { print $2 }')
    [ -n "$needs" ] || die "cannot tell which macOS $(basename "$file") needs"
    minos=$(printf '%s\n%s\n' "$minos" "$needs" | sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1)
done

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
    <key>CFBundleDocumentTypes</key>
    <array>
        <dict>
            <key>CFBundleTypeName</key><string>SQL file</string>
            <key>CFBundleTypeRole</key><string>Editor</string>
            <key>LSHandlerRank</key><string>Alternate</string>
            <key>CFBundleTypeExtensions</key><array><string>sql</string></array>
        </dict>
    </array>
    <key>NSPrincipalClass</key><string>NSApplication</string>
    <key>NSHighResolutionCapable</key><true/>
    <key>NSDownloadsFolderUsageDescription</key><string>Vein reads and writes the files you choose to import, export, open or save.</string>
    <key>NSDesktopFolderUsageDescription</key><string>Vein reads and writes the files you choose to import, export, open or save.</string>
    <key>NSDocumentsFolderUsageDescription</key><string>Vein keeps saved queries in Documents, and reads and writes the files you choose.</string>
    <key>NSRemovableVolumesUsageDescription</key><string>Vein reads and writes the files you choose to import, export, open or save.</string>
    <key>NSNetworkVolumesUsageDescription</key><string>Vein reads and writes the files you choose to import, export, open or save.</string>
    <key>ATSApplicationFontsPath</key><string>Fonts</string>
</dict>
</plist>
PLIST
printf 'APPL????' > "$contents/PkgInfo"
plutil -lint "$contents/Info.plist" >/dev/null || die "Info.plist is invalid"

# --- Signature -------------------------------------------------------------------------
# Rewriting load commands breaks signatures, and Apple silicon refuses unsigned code.
identity="${VEIN_SIGN_IDENTITY:--}"
# Notarisation wants the hardened runtime and a timestamp from Apple.
sign() {
    if [ "$identity" = - ]; then codesign --force --sign - "$1"
    else codesign --force --options runtime --timestamp --sign "$identity" "$1"; fi
}
for f in "$frameworks"/*; do
    [ -f "$f" ] || continue
    sign "$f"
done
sign "$app"
codesign --verify --deep --strict "$app" || die "signature does not verify"

# Puts the bundle $1 at $2. The old one is moved aside, not removed, until the new one
# is complete and verified there.
replace_app() {
    local new="$2.new.$$" old="$2.old.$$"
    rm -rf "$new" "$old"
    if ! cp -R "$1" "$new" || ! codesign --verify --deep --strict "$new"; then
        rm -rf "$new"
        die "could not copy the app to $2; what was there is untouched"
    fi
    if [ -e "$2" ]; then mv "$2" "$old" || { rm -rf "$new"; die "cannot move $2 aside"; }; fi
    if ! mv "$new" "$2"; then
        [ ! -e "$old" ] || mv "$old" "$2"
        rm -rf "$new"
        die "could not put the app at $2"
    fi
    rm -rf "$old"
}

replace_app "$app" "$dist/Vein.app"
echo "built $dist/Vein.app"

if [ "$install" -eq 1 ]; then
    applications="${VEIN_APPLICATIONS:-/Applications}"
    replace_app "$dist/Vein.app" "$applications/Vein.app"
    echo "installed $applications/Vein.app"
fi
