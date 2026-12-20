#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build
check() {
    local test=$1;shift
    swiftc Sources/Localization.swift -swift-version 5 -target arm64-apple-macos14.0 "$@" "Tests/$test.swift" -o "build/$test"
    "build/$test"
}
check Checks Sources/{SystemPermissions,Hardware,Clock,StripLayout,Access}.swift
check DiskCheck Sources/Storage.swift
check LargeFileCheck Sources/LargeFile.swift
check TrafficCheck Sources/Traffic.swift
check RAMCheck Sources/{Workshop,Traffic,Vitals,Storage}.swift
check ClipCheck Sources/{Workshop,Clips}.swift
check StyleCheck Sources/{Plans,Directory,Workshop}.swift
bash Tools/DevTests.sh
bash Tools/DailyTests.sh
bash Tools/EngineTests.sh

bash Tools/LanguageTests.sh
