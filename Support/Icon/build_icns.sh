#!/bin/bash
# Support/Icon/AppIcon.icns dosyasını yeniden üretir.
set -euo pipefail
cd "$(dirname "$0")"
swift make_icon.swift icon_1024.png
rm -rf AppIcon.iconset && mkdir AppIcon.iconset
for s in 16 32 128 256 512; do
  sips -z $s $s icon_1024.png --out AppIcon.iconset/icon_${s}x${s}.png >/dev/null
  sips -z $((s*2)) $((s*2)) icon_1024.png --out AppIcon.iconset/icon_${s}x${s}@2x.png >/dev/null
done
iconutil -c icns AppIcon.iconset -o AppIcon.icns
rm -rf AppIcon.iconset
cp icon_1024.png ../../icon-preview.png && rm icon_1024.png
echo "AppIcon.icns hazır"
