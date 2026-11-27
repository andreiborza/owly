#!/bin/zsh
# Makes Resources/AppIcon.icns and the README image icon/AppIcon.png from icon/AppIcon.svg.
# Google Chrome renders the SVG.
set -e
cd "${0:A:h}"

tmp=$(mktemp -d)
"/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --hide-scrollbars \
    --user-data-dir="$tmp/profile" --allow-file-access-from-files --force-device-scale-factor=1 \
    --window-size=1024,1024 --default-background-color=00000000 \
    --screenshot="$tmp/icon.png" "file://$PWD/AppIcon.svg" >/dev/null 2>&1

set=$tmp/AppIcon.iconset
mkdir "$set"
for size in 16 32 128 256 512; do
    sips -z $size $size "$tmp/icon.png" --out "$set/icon_${size}x${size}.png" >/dev/null
    sips -z $((size * 2)) $((size * 2)) "$tmp/icon.png" --out "$set/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$set" -o ../Resources/AppIcon.icns
sips -z 256 256 "$tmp/icon.png" --out AppIcon.png >/dev/null
rm -rf "$tmp"
