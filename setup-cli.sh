#!/bin/zsh
# One-time setup for the command-line tool (`./clock`).
#
# Creates a Python environment with the Bluetooth library, then builds "Clock Bridge.app".
# macOS only lets an app that declares why it wants Bluetooth use it, so `./clock` runs
# neonclock.py inside that small app. The first `./clock scan` shows the system's Bluetooth
# permission prompt for Clock Bridge.
set -e
cd "${0:A:h}"

python3 -m venv .venv
.venv/bin/pip install -q -r requirements.txt

APP="Clock Bridge.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cc -O2 -DPYTHON="\"$PWD/.venv/bin/python\"" -DSCRIPT="\"$PWD/neonclock.py\"" \
  -o "$APP/Contents/MacOS/clock-bridge" bridge-src/launcher.c
cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>local.neonclock.bridge</string>
  <key>CFBundleName</key><string>Clock Bridge</string>
  <key>CFBundleExecutable</key><string>clock-bridge</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleShortVersionString</key><string>1.0</string>
  <key>LSUIElement</key><true/>
  <key>NSBluetoothAlwaysUsageDescription</key><string>Clock Bridge talks to your Neonworks Divergence Clock over Bluetooth.</string>
</dict>
</plist>
PLIST
codesign -s - --force "$APP"
echo "ready: try ./clock scan"
