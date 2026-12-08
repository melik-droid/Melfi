#!/usr/bin/env bash
# Renders every app icon and in-app mark from the logo kit. Needs rsvg-convert and sips.
# Run: ./tool/gen_app_icons.sh (after docs/design/logo/melfi/build.py if the logo changed)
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

kit=docs/design/logo/melfi
rounded=$kit/icons/app-icon.svg
square=$kit/icons/app-icon-square.svg
maskable=$kit/icons/maskable.svg

# Android before 8 shows these; newer versions use the vector layers below.
for pair in mdpi:48 hdpi:72 xhdpi:96 xxhdpi:144 xxxhdpi:192; do
  render "$rounded" "${pair#*:}" "android/app/src/main/res/mipmap-${pair%:*}/ic_launcher.png"
done

cp "$kit"/android/drawable/*.xml android/app/src/main/res/drawable/
cp "$kit/android/mipmap-anydpi-v26/ic_launcher.xml" android/app/src/main/res/mipmap-anydpi-v26/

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

render "$kit/icons/favicon.svg" 48 web/favicon.png
for size in 192 512; do
  render "$rounded" "$size" "web/icons/Icon-$size.png"
  render "$maskable" "$size" "web/icons/Icon-maskable-$size.png"
done

for theme in light dark; do
  render "$kit/app/mark-$theme.svg" 96 "assets/brand/mark-$theme.png"
  rsvg-convert -h 96 "$kit/app/lockup-$theme.svg" -o "assets/brand/lockup-$theme.png"
done

echo "Icons rendered."
