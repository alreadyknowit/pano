#!/bin/bash
# build/Pano.app'ten sürükle-bırak kurulumlu dist/Pano-<sürüm>.dmg oluşturur.
# Kullanım: ./make_dmg.sh   (önce ./build.sh çalıştırılır)
set -euo pipefail
cd "$(dirname "$0")"

./build.sh
VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Support/Info.plist)"
DMG="dist/Pano-$VERSION.dmg"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

echo "==> DMG hazırlanıyor ($DMG)…"
cp -R build/Pano.app "$STAGE/"
ln -s /Applications "$STAGE/Applications"
mkdir -p dist
rm -f "$DMG"
hdiutil create -volname "Pano" -srcfolder "$STAGE" -ov -format UDZO -imagekey zlib-level=9 "$DMG" >/dev/null
echo "==> Tamam: $DMG ($(du -h "$DMG" | cut -f1))"
