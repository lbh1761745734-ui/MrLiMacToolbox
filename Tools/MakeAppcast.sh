#!/bin/bash
# Create and verify an Ed25519-signed release feed without publishing it.
set -euo pipefail
[[ $# -eq 1 && -f "$1" && "$(basename "$1")" = MrLiMacToolbox.dmg ]] || {
    echo "Usage: bash Tools/MakeAppcast.sh /path/to/MrLiMacToolbox.dmg" >&2; exit 2; }
dir=$(cd "$(dirname "$1")" && pwd)
cd "$(dirname "$0")/.."
dist=$(bash Tools/Sparkle.sh)
key() { /usr/bin/plutil -extract "$1" raw -o - "${2:-Info.plist}"; }
account=$(key CFBundleIdentifier)
version=$(key CFBundleShortVersionString)
feed=$(key SUFeedURL)
[[ "$version" =~ ^[0-9]+(\.[0-9]+)*$ && "$feed" == https://github.com/*/*/releases/latest/download/appcast.xml ]]
release="${feed%/latest/download/appcast.xml}/download/v$version/"
publishedKey=$(key SUPublicEDKey)
[[ "$("$dist/bin/generate_keys" --account "$account" -p)" == "$publishedKey" ]] || {
    echo "The signing key for $account is missing or does not match Info.plist." >&2; exit 1; }
tmp=$(mktemp -d "$dir/.sign.XXXXXXXX")
mount="$tmp/mount"
mounted=0
cleanup() {
    if [[ "$mounted" == 1 ]]; then /usr/bin/hdiutil detach "$mount" -quiet || return; fi
    rm -rf "$tmp"
}
trap cleanup EXIT
mkdir "$mount" "$tmp/release"
image="$tmp/release/MrLiMacToolbox.dmg"
cp "$dir/MrLiMacToolbox.dmg" "$image"
/usr/bin/hdiutil verify "$image" -quiet
/usr/bin/hdiutil attach -quiet -readonly -nobrowse -noautoopen -mountpoint "$mount" "$image"
mounted=1
apps=("$mount"/*.app)
[[ ${#apps[@]} == 1 && -d "${apps[0]}" && ! -L "${apps[0]}" ]]
/usr/bin/codesign --verify --deep --strict "${apps[0]}"
for field in CFBundleIdentifier CFBundleVersion CFBundleShortVersionString LSMinimumSystemVersion SUFeedURL SUPublicEDKey SUVerifyUpdateBeforeExtraction SURequireSignedFeed; do
    [[ "$(key "$field" "${apps[0]}/Contents/Info.plist")" == "$(key "$field")" ]] || {
        echo "Unexpected $field in DMG" >&2; exit 1; }
done
[[ -f "${apps[0]}/Contents/Frameworks/Sparkle.framework/Sparkle" ]]
/usr/bin/hdiutil detach "$mount" -quiet
mounted=0
"$dist/bin/generate_appcast" --account "$account" --download-url-prefix "$release" "$tmp/release"
swift Tools/VerifyAppcast.swift Info.plist "$tmp/release/appcast.xml" "$dir/MrLiMacToolbox.dmg"
mv -f "$tmp/release/appcast.xml" "$dir/appcast.xml"
echo "For GitHub release v$version: $dir/MrLiMacToolbox.dmg and $dir/appcast.xml"
