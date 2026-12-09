#!/bin/bash
# Regenerates the app icon from scripts/render_icon.swift. Run it only after changing the icon.
#   Resources/AppIcon.icns  classic icon for macOS 14 and 15
#   Resources/Assets.car    layered icon for macOS 26 and later (needs Xcode 26 or newer)
set -euo pipefail
cd "$(dirname "$0")/.."

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
swift scripts/render_icon.swift "$WORK/art"

ICONSET="$WORK/AppIcon.iconset"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
  sips -z $size $size "$WORK/art/icon-1024.png" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
  sips -z $((size * 2)) $((size * 2)) "$WORK/art/icon-1024.png" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$ICONSET" -o Resources/AppIcon.icns
echo "Wrote Resources/AppIcon.icns"

# Icon Composer document, compiled into an asset catalog.
ICON="$WORK/AppIcon.icon"
mkdir -p "$ICON/Assets"
cp "$WORK"/art/layer-*.png "$ICON/Assets/"
cat > "$ICON/icon.json" <<'JSON'
{
  "fill" : {
    "automatic-gradient" : "extended-srgb:0.07843,0.31373,0.72157,1.00000"
  },
  "groups" : [
    {
      "layers" : [ { "image-name" : "layer-bolt.png", "name" : "bolt" } ],
      "shadow" : { "kind" : "neutral", "opacity" : 0.5 },
      "translucency" : { "enabled" : false, "value" : 0.5 }
    },
    {
      "layers" : [ { "image-name" : "layer-bars.png", "name" : "bars" } ],
      "shadow" : { "kind" : "layer-color", "opacity" : 0.5 },
      "translucency" : { "enabled" : true, "value" : 0.2 }
    },
    {
      "layers" : [ { "image-name" : "layer-background.png", "name" : "background" } ]
    }
  ],
  "supported-platforms" : {
    "squares" : [ "macOS" ]
  }
}
JSON

# Use full Xcode even when the Command Line Tools are the active developer folder.
if ! xcrun --find actool >/dev/null 2>&1 && [ -d /Applications/Xcode.app ]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
# actool also writes its own AppIcon.icns, so compile apart and keep only Assets.car.
mkdir -p "$WORK/compiled"
xcrun actool "$ICON" --compile "$WORK/compiled" --platform macosx --target-device mac \
  --minimum-deployment-target 14.0 --app-icon AppIcon \
  --output-partial-info-plist "$WORK/compiled/partial.plist" >"$WORK/actool.log" 2>&1 \
  || { cat "$WORK/actool.log"; exit 1; }
cp "$WORK/compiled/Assets.car" Resources/Assets.car
echo "Wrote Resources/Assets.car"
