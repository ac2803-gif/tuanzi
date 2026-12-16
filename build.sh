#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
out="${1:-$PWD/build}"
mkdir -p "$out"
out="$(cd "$out" && pwd)"
temp="$(mktemp -d "${TMPDIR:-/tmp}/tuanzi.XXXXXXXX")"
trap 'rm -rf "$temp"' EXIT
export MACOSX_DEPLOYMENT_TARGET=13.0
export CLANG_MODULE_CACHE_PATH="${SWIFT_MODULE_CACHE:-$temp/cache}"
app="$out/Tuanzi.app"
mkdir -p "$temp/Tuanzi.iconset" "$app/Contents/MacOS" "$app/Contents/Resources"
swiftc -module-cache-path "$CLANG_MODULE_CACHE_PATH" Sources/Pug.swift Sources/Pet.swift Sources/Greeting.swift Sources/Care.swift Sources/Companion.swift Sources/Fidgets.swift Sources/Decoration.swift Sources/Wardrobe.swift Tools/*.swift -o "$temp/test"
"$temp/test" "$temp"

cp "$temp/Tuanzi.icns" "$app/Contents/Resources/Tuanzi.icns"
cp "$temp/Tuanzi.gif" "$out/Tuanzi.gif"
cp "$temp/GIF/悬停与待机.gif" "$out/Hover.gif"
cp "$temp/Care.gif" "$out/Care.gif"
cp "$temp/Fidgets.gif" "$out/Fidgets.gif"
cp "$temp/Preview.html" "$out/Preview.html"
cp "$temp/Travel.html" "$out/Travel.html"
cp "$temp/Travel.html" Travel/Items.json "$app/Contents/Resources/"
(cd "$temp" && /usr/bin/zip -qr "Tuanzi-Actions.zip" PNG GIF)
cp "$temp/Tuanzi-Actions.zip" "$out/"
cp Pug.png Actions.png "$app/Contents/Resources/"
cp Info.plist "$app/Contents/"
swiftc -module-cache-path "$CLANG_MODULE_CACHE_PATH" -O Sources/*.swift -framework AppKit -framework WebKit -o "$temp/Tuanzi"
cp "$temp/Tuanzi" "$app/Contents/MacOS/Tuanzi"
codesign --force --sign - "$app"
codesign --verify --strict --verbose=2 "$app"
