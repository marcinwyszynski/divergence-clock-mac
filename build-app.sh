#!/bin/zsh
# Builds "Divergence Clock.app" from app-src/ with the Command Line Tools (no Xcode needed).
#
#   ./build-app.sh                         build here, for this Mac's processor
#   OUT=dist UNIVERSAL=1 ./build-app.sh    build an Apple Silicon + Intel app into dist/
#
# The app's "Back to how it was" button sends the commands in backup.json if you have one
# (see `neonclock.py backup`), otherwise those in app-src/default-restore.json.
# Set DEFAULT_RESTORE=1 to ignore backup.json.
#
# VERSION sets the app's version (releases pass the tag); otherwise it comes from `git describe`.
set -e
cd "${0:A:h}"
OUT="${OUT:-.}"
VERSION="${VERSION:-$(git describe --tags --always 2>/dev/null | sed 's/^v//')}"
VERSION="${VERSION:-dev}"
BUILD="${BUILD:-1}"
APP="$OUT/Divergence Clock.app"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

mkdir -p "$OUT"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$WORK/icon.iconset"

SOURCES=(app-src/App.swift app-src/Theme.swift app-src/Tubes.swift app-src/ClockLink.swift
         app-src/ColorWheel.swift app-src/ContentView.swift)
build_slice() {
  swiftc -O -swift-version 5 -parse-as-library -target "$1-apple-macos14.0" $SOURCES -o "$2"
}
if [[ -n "$UNIVERSAL" ]]; then
  build_slice arm64 "$WORK/arm64"
  build_slice x86_64 "$WORK/x86_64"
  lipo -create "$WORK/arm64" "$WORK/x86_64" -output "$APP/Contents/MacOS/DivergenceClock"
else
  build_slice "$(uname -m)" "$APP/Contents/MacOS/DivergenceClock"
fi

swift app-src/make-icon.swift "$WORK/icon.png"
for s in 16 32 128 256 512; do
  sips -z $s $s "$WORK/icon.png" --out "$WORK/icon.iconset/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) "$WORK/icon.png" --out "$WORK/icon.iconset/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$WORK/icon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"

if [[ -f backup.json && -z "$DEFAULT_RESTORE" ]]; then
  cp backup.json "$APP/Contents/Resources/restore.json"
else
  cp app-src/default-restore.json "$APP/Contents/Resources/restore.json"
fi

cat > "$APP/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleIdentifier</key><string>local.neonclock.app</string>
  <key>CFBundleName</key><string>Divergence Clock</string>
  <key>CFBundleDisplayName</key><string>Divergence Clock</string>
  <key>CFBundleExecutable</key><string>DivergenceClock</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>CFBundleShortVersionString</key><string>1.0.0</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSBluetoothAlwaysUsageDescription</key><string>Divergence Clock talks to your Neonworks clock over Bluetooth.</string>
</dict>
</plist>
PLIST
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $VERSION" -c "Set :CFBundleVersion $BUILD" "$APP/Contents/Info.plist"
codesign -s - --force "$APP"
echo "built $APP ($VERSION)"
