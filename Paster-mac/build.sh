#!/bin/bash
# Build Paster.app from Sources/ (native macOS port of github.com/wed0n/Paster)
set -euo pipefail
cd "$(dirname "$0")"

APP="build/Paster.app"
BIN="$APP/Contents/MacOS/Paster"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

swiftc -O \
    -swift-version 5 \
    -target arm64-apple-macos11.0 \
    -framework Cocoa \
    -framework ApplicationServices \
    Sources/*.swift \
    -o "$BIN"

chmod +x "$BIN"

# Ad-hoc signature so macOS can record the app in the Accessibility (TCC) list.
codesign --force --sign - "$APP"

echo "Built: $APP"
