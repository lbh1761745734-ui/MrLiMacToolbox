#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
for f in Tests/Daily*.swift; do
   base=$(basename "$f" .swift)
   swiftc Sources/Localization.swift Sources/SystemPermissions.swift -target arm64-apple-macos14.0 -swift-version 5 Sources/Daily*.swift Sources/Workshop.swift "$f" -o "build/test$base"
   "build/test$base"
done
