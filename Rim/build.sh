#!/usr/bin/env bash
# Builds build/Rim.app (needs only Xcode Command Line Tools: xcode-select --install)
set -euo pipefail
cd "$(dirname "$0")"

OUT="build/Rim.app"
mkdir -p build
swift build -c release

rm -rf "$OUT"
mkdir -p "$OUT/Contents/MacOS" "$OUT/Contents/Resources"
cp .build/release/Rim "$OUT/Contents/MacOS/Rim"
cp Resources/Info.plist "$OUT/Contents/Info.plist"

# App icon (optional; skipped silently if it fails)
if swift Scripts/icon.swift build/icon_1024.png 2>/dev/null; then
  SET=build/Rim.iconset; rm -rf "$SET"; mkdir -p "$SET"
  for s in 16 32 128 256 512; do
    sips -z $s $s build/icon_1024.png --out "$SET/icon_${s}x${s}.png" >/dev/null
    sips -z $((s*2)) $((s*2)) build/icon_1024.png --out "$SET/icon_${s}x${s}@2x.png" >/dev/null
  done
  iconutil -c icns "$SET" -o "$OUT/Contents/Resources/Rim.icns" || true
fi

codesign --force --sign - "$OUT"
echo "✓ Built $OUT"
