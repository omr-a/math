#!/usr/bin/env bash
# One command: build, install to /Applications, launch.
set -euo pipefail
cd "$(dirname "$0")"
./build.sh
pkill -x Rim 2>/dev/null || true
rm -rf /Applications/Rim.app
cp -R build/Rim.app /Applications/Rim.app
xattr -cr /Applications/Rim.app
open /Applications/Rim.app
echo "✓ Installed in /Applications and launched. Look for the icon in the menu bar."
