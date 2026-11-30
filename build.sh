#!/bin/sh
# Builds build/WiiMBar.app (release, ad-hoc signed) and build/WiiMBar.zip.
# Universal by default; WIIMBAR_ARCHS=native builds for this Mac only (faster).
set -eu
cd "$(dirname "$0")"

if [ "${WIIMBAR_ARCHS:-universal}" = native ]; then
  ARCHS=""
else
  ARCHS="--arch arm64 --arch x86_64"
fi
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
