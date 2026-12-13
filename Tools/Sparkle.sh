#!/bin/bash
# The official SPM archive contains the framework, license and publishing tools.
set -euo pipefail
cd "$(dirname "$0")/.."
version=2.10.1
sha=4c2e48a3e50ebcc2c88a58a4c7264a1a99c3c31857ce754357afb9cdb323022a
asset=673946482
base="$PWD/build/Sparkle-$version"
mkdir -p "$base"
archive="$base/Sparkle.zip"
temp=$(mktemp -d "$base/unpack.XXXXXXXX")
trap 'rm -rf "$temp"' EXIT
valid() {
    [[ -f "$1" ]] && [[ "$(/usr/bin/shasum -a 256 "$1" | cut -c1-64)" == "$sha" ]]
}
if ! valid "$archive"; then
    args=(-fsSL --proto '=https' --proto-redir '=https' --connect-timeout 12 --max-time 900 --retry 1)
    /usr/bin/curl "${args[@]}" -H 'Accept: application/octet-stream' \
        "https://api.github.com/repos/sparkle-project/Sparkle/releases/assets/$asset" -o "$temp/archive.zip" ||
        /usr/bin/curl "${args[@]}" "https://github.com/sparkle-project/Sparkle/releases/download/$version/Sparkle-for-Swift-Package-Manager.zip" -o "$temp/archive.zip"
    valid "$temp/archive.zip" || { echo "Sparkle download failed checksum verification." >&2; exit 1; }
    mv "$temp/archive.zip" "$archive"
fi
/usr/bin/ditto -x -k "$archive" "$temp/distribution"
framework=Sparkle.xcframework/macos-arm64_x86_64/Sparkle.framework
/usr/bin/codesign --verify --strict --deep "$temp/distribution/$framework"
for tool in generate_keys sign_update generate_appcast; do
    /usr/bin/codesign --verify --strict "$temp/distribution/bin/$tool"
done
# Always extract from the verified archive instead of trusting unpacked files.
destination="$base/distribution"
if [[ -e "$destination" || -L "$destination" ]]; then
    mv "$destination" "$temp/previous"
fi
mv "$temp/distribution" "$destination"
if [[ -n "${1:-}" ]]; then
    target="$1"
    test -f "$target/Contents/Info.plist"
    mkdir -p "$target/Contents/Frameworks"
    embedded="$target/Contents/Frameworks/Sparkle.framework"
    if [[ -e "$embedded" || -L "$embedded" ]]; then mv "$embedded" "$temp/old.framework"; fi
    /usr/bin/ditto "$destination/$framework" "$embedded"
    cp "$destination/LICENSE" "$target/Contents/Resources/Sparkle-LICENSE.txt"
fi
printf '%s\n' "$destination"
