#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mode="${1:-release}"
options=("-O")
case "$mode" in
    release) name="李先生Mac工具箱" ;;
    review) name="李先生Mac工具箱" ;;
    art) name="Artboard"; options=(-Onone -D ARTBOARD) ;;
    *) echo "Usage: bash build.sh [release|review|art]"; exit 2 ;;
esac
mkdir -p build
out="$PWD/build/$name.app"
# Stage each bundle from scratch. Old builds can contain different local assets.
stage=$(mktemp -d "$PWD/build/assemble.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
target="$stage/$name.app"
mkdir -p "$target/Contents/MacOS" "$target/Contents/Resources" "$stage/Lid.iconset"
cp Info.plist "$target/Contents/"
if [[ "$mode" != release ]]; then
    /usr/bin/plutil -replace CFBundleIdentifier -string "com.lixiansheng.MacToolbox.$mode" "$target/Contents/Info.plist"
    for key in CFBundleName CFBundleDisplayName; do /usr/bin/plutil -replace "$key" -string "$name" "$target/Contents/Info.plist"; done
fi
for n in 16 32 128 256 512; do
    sips -z "$n" "$n" Assets/Icon.png --out "$stage/Lid.iconset/icon_${n}x${n}.png" >/dev/null
    sips -z "$((n*2))" "$((n*2))" Assets/Icon.png --out "$stage/Lid.iconset/icon_${n}x${n}@2x.png" >/dev/null
done
iconutil -c icns "$stage/Lid.iconset" -o "$target/Contents/Resources/Lid.icns"
cp Assets/Owl.png "$target/Contents/Resources/"
for folder in Key Sounds Flight; do [[ -d "Assets/$folder" ]] || continue; ditto "Assets/$folder" "$target/Contents/Resources/$folder"; done
if [[ -f Locales/en.json ]]; then
    ditto Locales "$target/Contents/Resources/Locales"
    if [[ -d Locales/Bundles ]]; then
        ditto Locales/Bundles "$target/Contents/Resources"
        rm -rf "$target/Contents/Resources/Locales/Bundles"
    fi
fi
for manual in Manuals/User-Guide-*.pdf; do
    if [[ -f "$manual" ]]; then cp "$manual" "$target/Contents/Resources/"; fi
done
for code in WeChat Alipay; do
    destination="$target/Contents/Resources/$code.png"
    if [[ -f "Support/$code.png" ]]; then
        cp "Support/$code.png" "$destination"
    elif [[ -f "$destination" ]]; then
        rm "$destination"
    fi
done
if [[ "$mode" = release ]]; then
    bash Tools/Sparkle.sh "$target" >/dev/null
    options+=(-D TOOLBOX_SPARKLE -F "$target/Contents/Frameworks" -framework Sparkle -Xlinker -rpath -Xlinker '@executable_path/../Frameworks')
fi
bash Tools/EngineBuild.sh "$target"
swiftc -target arm64-apple-macos14.0 -swift-version 5 -whole-module-optimization ${options[@]+"${options[@]}"} -D SIGNED_ENGINE build/EngineSeal.swift Sources/*.swift -o "$target/Contents/MacOS/Toolbox"
codesign --force --sign - --timestamp=none "$target"
codesign --verify --strict --deep "$target"
if [[ -e "$out" || -L "$out" ]]; then mv "$out" "$stage/previous.app"; fi
if ! mv "$target" "$out"; then
    if [[ -e "$stage/previous.app" ]]; then mv "$stage/previous.app" "$out"; fi
    exit 1
fi
echo "$out"
