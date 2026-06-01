#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

echo "==> Building SeestarManager (release, arm64)…"
swift build -c release --arch arm64

if [ ! -f build/AppIcon.icns ]; then
    echo "==> AppIcon.icns missing — generating"
    tools/make_icon.sh
fi

APP="build/SeestarManager.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
mkdir -p "$APP/Contents/Resources"

cp ".build/arm64-apple-macosx/release/SeestarManager" "$APP/Contents/MacOS/SeestarManager"
cp "Resources/Info.plist" "$APP/Contents/Info.plist"
cp "build/AppIcon.icns" "$APP/Contents/Resources/AppIcon.icns"
chmod +x "$APP/Contents/MacOS/SeestarManager"

echo "==> Built $APP"
echo "Launch with:  open $APP"
