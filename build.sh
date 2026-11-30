#!/bin/sh
# Builds build/WiiMBar.app (release, universal, ad-hoc signed) and build/WiiMBar.zip.
set -eu
cd "$(dirname "$0")"

ARCHS="--arch arm64 --arch x86_64"
swift build -c release $ARCHS
BIN="$(swift build -c release $ARCHS --show-bin-path)/WiiMBar"

APP=build/WiiMBar.app
rm -rf "$APP" build/WiiMBar.zip
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/WiiMBar"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP"
ditto -c -k --keepParent "$APP" build/WiiMBar.zip

echo "Built $APP and build/WiiMBar.zip"
