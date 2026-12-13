#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p build
for check in Notice Hooks Project; do
    target="build/Dev${check}Tests"
    case "$check" in
        Notice) files=(Sources/Dev{Error,Hooks,Model,Project}.swift Tests/DevCommand.swift) ;;
        Hooks) files=(Sources/Dev{Error,Hooks}.swift Tests/DevCommand.swift) ;;
        Project) files=(Sources/Dev{Error,Project}.swift) ;;
    esac
    swiftc Sources/Localization.swift -target arm64-apple-macos14.0 -swift-version 5 "${files[@]}" "Tests/Dev${check}Test.swift" -o "$target"
    "$target"
done
swiftc Sources/Localization.swift -typecheck -target arm64-apple-macos14.0 -swift-version 5 Sources/Workshop.swift Sources/Dev*.swift
echo 'PASS TaskPanel & DevPanel type check'
