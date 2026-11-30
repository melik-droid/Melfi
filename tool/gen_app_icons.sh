#!/usr/bin/env bash
# Renders every app icon and in-app mark from the SVGs. Needs rsvg-convert and sips.
# Run: ./tool/gen_app_icons.sh
set -euo pipefail
cd "$(dirname "$0")/.."

render() { # source size target
  rsvg-convert -w "$2" -h "$2" "$1" -o "$3"
}

# iOS rejects icons with an alpha channel; a JPEG round trip removes it.
opaque() {
  local tmp="${1%.png}.tmp.jpg"
  sips -s format jpeg -s formatOptions best "$1" --out "$tmp" >/dev/null
  sips -s format png "$tmp" --out "$1" >/dev/null
  rm "$tmp"
}

rounded=assets/brand/app-icon.svg
square=assets/brand/app-icon-square.svg
maskable=assets/brand/maskable.svg
foreground=assets/brand/foreground.svg
symbols=docs/design/logo/symbol

for pair in mdpi:48 hdpi:72 xhdpi:96 xxhdpi:144 xxxhdpi:192; do
  render "$rounded" "${pair#*:}" "android/app/src/main/res/mipmap-${pair%:*}/ic_launcher.png"
done

# Android 8+ adaptive icon: a 108 dp layer over the background colour.
for pair in mdpi:108 hdpi:162 xhdpi:216 xxhdpi:324 xxxhdpi:432; do
  render "$foreground" "${pair#*:}" "android/app/src/main/res/mipmap-${pair%:*}/ic_launcher_foreground.png"
done

ios=ios/Runner/Assets.xcassets/AppIcon.appiconset
# "file pixels" for every image listed in Contents.json
python3 -I -c '
import json, sys
for i in json.load(open(sys.argv[1]))["images"]:
    side = float(i["size"].split("x")[0]) * int(i["scale"].rstrip("x"))
    print(i["filename"], round(side))
' "$ios/Contents.json" | sort -u | while read -r file pixels; do
  render "$square" "$pixels" "$ios/$file"
  opaque "$ios/$file"
done

render docs/design/logo/icons/favicon.svg 48 web/favicon.png
for size in 192 512; do
  render "$rounded" "$size" "web/icons/Icon-$size.png"
  render "$maskable" "$size" "web/icons/Icon-maskable-$size.png"
done

render "$symbols/melik-symbol-small-color.svg" 96 assets/brand/mark-light.png
render "$symbols/melik-symbol-small-dark.svg" 96 assets/brand/mark-dark.png

echo "Icons rendered."
