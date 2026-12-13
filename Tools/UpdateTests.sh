#!/bin/bash
# After the first Sparkle download, the entire test runs locally.
set -euo pipefail
cd "$(dirname "$0")/.."
dist=$(bash Tools/Sparkle.sh)
frame="$dist/Sparkle.xcframework/macos-arm64_x86_64"
temp=$(mktemp -d "$PWD/build/UpdateTestXXXXXXXX")
trap 'rm -rf "$temp"' EXIT
dest="$temp/old/李先生Mac工具箱-更新测试.app/Contents"
mkdir -p "$dest"/{Frameworks,MacOS,Resources} "$temp/new"
ditto "$frame/Sparkle.framework" "$dest/Frameworks/Sparkle.framework"
cp Info.plist "$dest/"
swiftc -parse-as-library -swift-version 5 -target arm64-apple-macos14.0 -F "$frame" \
    -framework Sparkle -Xlinker -rpath -Xlinker '@executable_path/../Frameworks' \
    -D TOOLBOX_SPARKLE Sources/Updates.swift Tests/UpdateProbe.swift -o "$dest/MacOS/SparkleProbe"
swiftc Tools/VerifyAppcast.swift -o "$temp/verify"
ditto "$temp/old" "$temp/new"
python3 Tests/UpdateTest.py "$temp" "$dist/bin"
