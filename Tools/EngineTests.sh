#!/bin/bash
# No administrative authorization, power changes, fan writes, DDC traffic or visible windows.
set -euo pipefail
cd "$(dirname "$0")/.."
testdir="$(mktemp -d "${TMPDIR:-/tmp}/LiEngineTests.XXXXXXXX")"
trap '/bin/rm -rf "$testdir"' EXIT
build_test() {
    local name="$1"
    shift
    swiftc Sources/Localization.swift Sources/SystemPermissions.swift -target arm64-apple-macos14.0 -swift-version 5 "$@" "Tests/$name.swift" -o "$testdir/$name"
    "$testdir/$name"
}
build_test EngineRead Sources/EngineSensors.swift
build_test EngineBatteryTest Sources/EngineBattery.swift
build_test EngineChargeTest Sources/EngineCharge.swift
build_test EnginePowerTest Sources/EnginePower.swift
build_test EngineDisplayTest Sources/EngineDDC.swift
build_test EngineFanTest Sources/EngineSensors.swift Sources/EngineCooling.swift
build_test EnginePilotTest -D ENGINE_SIMULATE Sources/EngineSensors.swift Sources/EngineCooling.swift
build_test EngineGrantTest Sources/{EngineSensors,EngineCooling,EngineAccess,EngineLease,EnginePower}.swift
swiftc Sources/Localization.swift -target arm64-apple-macos14.0 -swift-version 5 -D ENGINE_FAN_HELPER -typecheck Sources/EngineSensors.swift Sources/EngineCooling.swift Tools/EngineHelper.swift
build_test EnginePanelTest Sources/Engine*.swift Sources/Workshop.swift
