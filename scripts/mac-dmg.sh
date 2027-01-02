#!/usr/bin/env bash
# Builds dist/Vein-VERSION-arm64.dmg and its .sha256 on a Mac.
#
#   VEIN_SIGN_IDENTITY   "Developer ID Application: ..." or its SHA-1. Unset: ad hoc, for trials.
#   To notarise, either
#     VEIN_NOTARY_PROFILE  a keychain profile (xcrun notarytool store-credentials), or
#     VEIN_NOTARY_KEY      path of an App Store Connect API key (.p8), with
#     VEIN_NOTARY_KEY_ID and VEIN_NOTARY_ISSUER
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
die() { echo "mac-dmg: $*" >&2; exit 1; }

identity="${VEIN_SIGN_IDENTITY:-}"
auth=()
if [ -n "${VEIN_NOTARY_PROFILE:-}" ]; then
    auth=(--keychain-profile "$VEIN_NOTARY_PROFILE")
elif [ -n "${VEIN_NOTARY_KEY:-}" ]; then
    auth=(--key "$VEIN_NOTARY_KEY" --key-id "${VEIN_NOTARY_KEY_ID:?}" --issuer "${VEIN_NOTARY_ISSUER:?}")
fi
[ ${#auth[@]} -eq 0 ] || [ -n "$identity" ] || die "notarising needs VEIN_SIGN_IDENTITY"

version=$("$root/scripts/version.sh")
"$root/scripts/mac-app.sh"
app="$root/dist/Vein.app"
dmg="$root/dist/Vein-$version-arm64.dmg"
work=$(mktemp -d "$root/dist/.dmg.XXXXXX")
trap 'rm -rf "$work"' EXIT

# Sends $1 to Apple and waits. notarytool can exit 0 for a refused submission.
notarise() {
    local result="$work/notary.plist" status id
    xcrun notarytool submit "$1" "${auth[@]}" --wait --output-format plist > "$result" || { cat "$result" >&2; die "could not submit $1"; }
    status=$(plutil -extract status raw "$result") || die "no status for $1"
    if [ "$status" != Accepted ]; then
        id=$(plutil -extract id raw "$result")
        xcrun notarytool log "$id" "${auth[@]}" >&2
        die "Apple answered $status for $1"
    fi
}

# The app is stapled too, so that it opens offline once copied out of the image.
if [ ${#auth[@]} -gt 0 ]; then
    ditto -c -k --keepParent "$app" "$work/Vein.zip"
    notarise "$work/Vein.zip"
    xcrun stapler staple "$app"
fi

mkdir "$work/image"
ditto "$app" "$work/image/Vein.app"
ln -s /Applications "$work/image/Applications"
rm -f "$dmg"
hdiutil create -quiet -volname Vein -srcfolder "$work/image" -fs HFS+ -format UDZO "$dmg"

if [ -n "$identity" ]; then codesign --force --timestamp --sign "$identity" "$dmg"; fi
if [ ${#auth[@]} -gt 0 ]; then
    notarise "$dmg"
    xcrun stapler staple "$dmg"
    spctl --assess --type open --context context:primary-signature "$dmg" || die "Gatekeeper refuses $dmg"
    spctl --assess --type execute "$app" || die "Gatekeeper refuses $app"
else
    echo "mac-dmg: not notarised: other Macs will refuse to open it" >&2
fi
(cd "$root/dist" && shasum -a 256 "$(basename "$dmg")" > "$(basename "$dmg").sha256")
echo "built $dmg"
