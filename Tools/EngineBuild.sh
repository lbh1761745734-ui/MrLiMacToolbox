#!/bin/bash
set -euo pipefail
[ -n "${1:-}" ] || exit 2
mkdir -p "$1/Contents/Helpers" build
out="$1/Contents/Helpers/Cooling"
swiftc -target arm64-apple-macos14.0 -swift-version 5 -O -D ENGINE_FAN_HELPER Sources/EngineSensors.swift Sources/EngineCooling.swift Tools/EngineHelper.swift -o "$out"
codesign --force --sign - --timestamp=none "$out"
hash=$(/usr/bin/shasum -a 256 "$out" | /usr/bin/cut -c1-64)
printf 'let engineHelperHash="%s"\n' "$hash" > build/EngineSeal.swift
