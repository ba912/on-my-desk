#!/bin/sh
# Builds a release binary and wraps it into build/On My Desk.app (no Xcode needed).
set -eu
cd "$(dirname "$0")/.."
swift build -c release
APP="build/On My Desk.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/OnMyDesk "$APP/Contents/MacOS/OnMyDesk"
[ -f Resources/AppIcon.icns ] && cp Resources/AppIcon.icns "$APP/Contents/Resources/"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleName</key><string>On My Desk</string>
  <key>CFBundleDisplayName</key><string>On My Desk</string>
  <key>CFBundleIdentifier</key><string>app.onmydesk.OnMyDesk</string>
  <key>CFBundleExecutable</key><string>OnMyDesk</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>0.1.0</string>
  <key>CFBundleVersion</key><string>1</string>
  <key>LSMinimumSystemVersion</key><string>14.0</string>
  <key>LSUIElement</key><true/>
  <key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$APP"
echo "Built $APP"
