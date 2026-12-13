#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export TOOLBOX_ROOT="$PWD"
export TOOLBOX_ART="$(mktemp -d "${TMPDIR:-/tmp}/MrLiInstaller.XXXXXXXX")"
trap 'rm -rf "$TOOLBOX_ART"' EXIT
target="$PWD/build/李先生Mac工具箱.app"
dest="${1:-$PWD/build/Release}"
mkdir -p "$dest"
codesign --verify --deep --strict "$target"
test -f "$target/Contents/Frameworks/Sparkle.framework/Sparkle"
test -f "$target/Contents/Resources/User-Guide-zh-Hans.pdf"
test -f "$target/Contents/Resources/User-Guide-en.pdf"
swift Tools/Installer/Design.swift "$TOOLBOX_ART"
dmgbuild -s Tools/Installer/settings.py "Mr. Li’s Mac Toolbox" "$TOOLBOX_ART/MrLiMacToolbox.dmg"
hdiutil verify "$TOOLBOX_ART/MrLiMacToolbox.dmg" -quiet
mv "$TOOLBOX_ART/MrLiMacToolbox.dmg" "$dest/MrLiMacToolbox.dmg"
