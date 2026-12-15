#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export MACOSX_DEPLOYMENT_TARGET=13.0
app="dist/Dive Longer.app"
mkdir -p "$app/Contents/"{MacOS,Resources} .build/AppIcon.iconset
cp -R Resources/*.lproj "$app/Contents/Resources/"
cp Tools/Info.plist "$app/Contents/"
plutil -lint "$app/Contents/Info.plist"
xcrun swiftc Tools/Icon.swift -o .build/icon
.build/icon .build/AppIcon.iconset
iconutil -c icns .build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
xcrun swiftc -O -whole-module-optimization -target "$(uname -m)-apple-macosx13.0" Sources/*.swift -o "$app/Contents/MacOS/DiveLonger"
codesign --force --sign "${SIGNING_IDENTITY:--}" "$app"
codesign --verify --strict "$app"
echo "Built $app"
