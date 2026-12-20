#!/bin/zsh
# Makes Resources/AppIcon.icns and docs/icon.png from the Nexaslate logo, Resources/AppIcon-source.png.
# The logo is shrunk a little inside a 1024-point canvas so it lines up with other Mac app icons.
set -euo pipefail
cd "${0:A:h}/.."

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
sips -z 960 960 Resources/AppIcon-source.png --out "$work/inner.png" >/dev/null
sips -p 1024 1024 "$work/inner.png" --out "$work/icon_1024.png" >/dev/null

set=$work/AppIcon.iconset
mkdir "$set"
for size in 16 32 128 256 512; do
  sips -z $size $size "$work/icon_1024.png" --out "$set/icon_${size}x${size}.png" >/dev/null
  sips -z $((size * 2)) $((size * 2)) "$work/icon_1024.png" --out "$set/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$set" -o Resources/AppIcon.icns
sips -z 256 256 "$work/icon_1024.png" --out docs/icon.png >/dev/null
echo "Made Resources/AppIcon.icns and docs/icon.png"
