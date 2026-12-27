#!/bin/zsh
# Builds "Divergence Clock.app" from app-src/ with the Command Line Tools (no Xcode needed).
#
#   ./build-app.sh                         build here, for this Mac's processor
#   OUT=dist UNIVERSAL=1 ./build-app.sh    build an Apple Silicon + Intel app into dist/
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

SOURCES=(app-src/App.swift app-src/Theme.swift app-src/Art.swift app-src/Tubes.swift app-src/ClockLink.swift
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

ICON=app-src/art/icon.png
for s in 16 32 128 256 512; do
  sips -z $s $s "$ICON" --out "$WORK/icon.iconset/icon_${s}x${s}.png" >/dev/null
  sips -z $((s*2)) $((s*2)) "$ICON" --out "$WORK/icon.iconset/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$WORK/icon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"

# pictures the app draws with (see app-src/Art.swift)
cp app-src/art/tube.jpg app-src/art/mesh.png app-src/art/digits.jpg app-src/art/base.jpg app-src/art/panel.jpg "$APP/Contents/Resources/"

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
