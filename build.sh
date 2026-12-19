#!/bin/bash
# Pano'yu derler ve build/Pano.app paketini oluşturur.
# Kullanım: ./build.sh            -> sadece derle
#           ./build.sh --install  -> derle, /Applications'a kopyala ve başlat
set -euo pipefail
cd "$(dirname "$0")"

ARCH_FLAGS=(--arch arm64 --arch x86_64)
echo "==> Swift derleniyor (release, universal: arm64 + x86_64)…"
if ! swift build -c release "${ARCH_FLAGS[@]}"; then
    echo "!! Universal derleme başarısız, yalnızca bu Mac'in mimarisi için derleniyor"
    ARCH_FLAGS=()
    swift build -c release
fi
BIN_DIR="$(swift build -c release ${ARCH_FLAGS[@]+"${ARCH_FLAGS[@]}"} --show-bin-path)"

APP="build/Pano.app"
echo "==> $APP oluşturuluyor…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Pano" "$APP/Contents/MacOS/Pano"
cp Support/Info.plist "$APP/Contents/Info.plist"
cp Support/Icon/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

echo "==> Ad-hoc imzalanıyor…"
codesign --force --deep --sign - "$APP"

if [[ "${1:-}" == "--install" ]]; then
    echo "==> /Applications/Pano.app kuruluyor…"
    pkill -x Pano 2>/dev/null || true
    rm -rf /Applications/Pano.app
    cp -R "$APP" /Applications/
    open /Applications/Pano.app
fi

echo "==> Tamam: $APP"
