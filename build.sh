#!/bin/bash
# Builds "build/Corner Clock.app" and build/Corner-Clock.dmg.
set -euo pipefail
cd "$(dirname "$0")"
app="build/Corner Clock.app"
rm -rf build
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" build/icon.iconset
swiftc -O -parse-as-library -swift-version 5 -enable-bare-slash-regex -target arm64-apple-macosx13.0 CornerClock.swift Themes.swift Update.swift -o "$app/Contents/MacOS/CornerClock"
swift icon.swift build/icon.png
for s in 16 32 128 256 512; do
  sips -z $s $s build/icon.png --out "build/icon.iconset/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) build/icon.png --out "build/icon.iconset/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns build/icon.iconset -o "$app/Contents/Resources/icon.icns"
rm -rf build/icon.iconset
cp Info.plist "$app/Contents/Info.plist"
codesign --force --sign - "$app"
codesign --verify --strict "$app"

mkdir build/dmg
ditto "$app" "build/dmg/Corner Clock.app"
ln -s /Applications build/dmg/Applications
hdiutil create -quiet -volname "Corner Clock" -srcfolder build/dmg -fs HFS+ -format UDZO build/Corner-Clock.dmg
rm -rf build/dmg
shasum -a 256 build/Corner-Clock.dmg
