#!/bin/bash
# Builds "SwiftDNS Bench.app" into ./build. Adapted from DNS Pulse's build_app.sh (MIT, see THIRD_PARTY_NOTICES.md).
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="SwiftDNS Bench"
EXECUTABLE="SwiftDNSBench"
BUNDLE_ID="app.swiftdnsbench.SwiftDNSBench"
VERSION="1.0.2"
BUILD_NUMBER="$(date +%Y%m%d%H%M)"

# Universal (Apple silicon and Intel) by default. ARCHS=arm64 scripts/build_app.sh builds for Apple silicon only, faster.
ARCHS="${ARCHS:-arm64 x86_64}"

# One build per architecture, joined with lipo: a multi-arch `swift build` needs full Xcode.
BINARIES=()
for arch in $ARCHS; do
  echo "Compiling (release, $arch)..."
  swift build -c release --product "$EXECUTABLE" --arch "$arch"
  BINARIES+=("$(swift build -c release --arch "$arch" --show-bin-path)/$EXECUTABLE")
done

APP="build/$APP_NAME.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
lipo -create "${BINARIES[@]}" -output "$APP/Contents/MacOS/$EXECUTABLE"
cp Resources/AppIcon.icns Resources/Assets.car "$APP/Contents/Resources/"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleDisplayName</key>
    <string>$APP_NAME</string>
    <key>CFBundleExecutable</key>
    <string>$EXECUTABLE</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIconName</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>$BUNDLE_ID</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>$BUILD_NUMBER</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.utilities</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSLocalNetworkUsageDescription</key>
    <string>SwiftDNS Bench tests the DNS server on your router or local network.</string>
</dict>
</plist>
PLIST

# Ad-hoc signature so the app runs locally on Apple silicon.
codesign --force --deep --sign - "$APP" >/dev/null
touch "$APP"
echo "Built $(pwd)/$APP"
