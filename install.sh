#!/bin/sh
# Builds WiiMBar from source on this Mac and installs it in Applications.
#   curl -fsSL https://raw.githubusercontent.com/heshuowang/wiim-menubar/main/install.sh | sh
# Run the same line to update. In a clone, ./install.sh builds that clone.
#
# A build made on this Mac isn't quarantined, so macOS asks for Local Network
# access as normal. A downloaded build that isn't notarised gets blocked silently.
set -eu

REPO=https://github.com/heshuowang/wiim-menubar.git

if ! xcrun --find swift >/dev/null 2>&1; then
  echo "WiiMBar needs Apple's developer tools. Run: xcode-select --install" >&2
  echo "Then run this again." >&2
  exit 1
fi

here=$(cd "$(dirname "$0")" && pwd)
if [ -f "$here/Package.swift" ] && grep -q WiiMBar "$here/Package.swift"; then
  src="$here"
else
  tmp=$(mktemp -d)
  trap 'rm -rf "$tmp"' EXIT
  echo "Downloading the source"
  git clone --depth 1 -q "$REPO" "$tmp/wiim-menubar"
  src="$tmp/wiim-menubar"
fi

echo "Building (this takes about a minute the first time)"
WIIMBAR_ARCHS=native "$src/build.sh" >/dev/null

dest=/Applications
[ -w "$dest" ] || dest="$HOME/Applications"
mkdir -p "$dest"

pkill -x WiiMBar 2>/dev/null || true
rm -rf "$dest/WiiMBar.app"
ditto "$src/build/WiiMBar.app" "$dest/WiiMBar.app"
open "$dest/WiiMBar.app"

echo "Installed WiiMBar in $dest. Click Allow when macOS asks about Local Network."
