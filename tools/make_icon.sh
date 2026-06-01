#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."

mkdir -p build
PNG=build/icon_1024.png
ICONSET=build/AppIcon.iconset
ICNS=build/AppIcon.icns

echo "==> Drawing 1024x1024 icon"
swift tools/make_icon.swift "$PNG"

echo "==> Generating iconset sizes"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
declare -a NAMES=(16x16 16x16@2x 32x32 32x32@2x 128x128 128x128@2x 256x256 256x256@2x 512x512 512x512@2x)
declare -a SIZES=(16    32      32    64      128     256       256     512       512     1024)
for i in "${!NAMES[@]}"; do
    sips -z "${SIZES[$i]}" "${SIZES[$i]}" "$PNG" --out "$ICONSET/icon_${NAMES[$i]}.png" >/dev/null
done

echo "==> Building .icns"
iconutil -c icns "$ICONSET" -o "$ICNS"

echo "==> Built $ICNS"
