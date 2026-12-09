#!/bin/bash
# Packs build/SwiftDNS Bench.app into a compressed disk image with an Applications shortcut, for the
# GitHub release. Run scripts/build_app.sh first.
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/SwiftDNS Bench.app"
[ -d "$APP" ] || { echo "Build the app first: scripts/build_app.sh" >&2; exit 1; }
VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$APP/Contents/Info.plist")"
DMG="build/SwiftDNS-Bench-$VERSION.dmg"

STAGING="$(mktemp -d)"
trap 'rm -rf "$STAGING"' EXIT
# Without extended attributes, so nothing from this Mac goes along.
ditto --norsrc --noextattr "$APP" "$STAGING/SwiftDNS Bench.app"
ln -s /Applications "$STAGING/Applications"

rm -f "$DMG"
hdiutil create -volname "SwiftDNS Bench" -srcfolder "$STAGING" -format UDZO -quiet "$DMG"
echo "Built $(pwd)/$DMG"
