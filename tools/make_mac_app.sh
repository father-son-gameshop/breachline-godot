#!/bin/bash
# Builds build/Breachline.app without the official export templates:
# the game is packed into a .pck (needs no templates) and run by a copy of the installed Godot runtime.
# For a proper export, install the Godot export templates and use Project > Export (preset "macOS").
# Refuses to overwrite an existing build/Breachline.app: remove it yourself first.
set -e
cd "$(dirname "$0")/.."
GODOT_APP=/Applications/Godot.app
APP=build/Breachline.app
if [ -e "$APP" ]; then echo "$APP exists; remove it first"; exit 1; fi
mkdir -p build
/opt/homebrew/bin/godot --headless --path . --export-pack "macOS" build/Breachline.pck
cp -R "$GODOT_APP" "$APP"
mv "$APP/Contents/MacOS/Godot" "$APP/Contents/MacOS/Breachline"
cp build/Breachline.pck "$APP/Contents/Resources/Breachline.pck"
PL="$APP/Contents/Info.plist"
plutil -replace CFBundleExecutable -string Breachline "$PL"
plutil -replace CFBundleName -string Breachline "$PL"
plutil -replace CFBundleDisplayName -string Breachline "$PL"
plutil -replace CFBundleIdentifier -string com.breachline.game "$PL"
codesign --force --deep --sign - "$APP" 2>/dev/null || echo "(ad-hoc signing skipped)"
echo "built $APP ($(du -sh "$APP" | cut -f1))"
