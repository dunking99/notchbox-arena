#!/bin/zsh
set -e
cd "$(dirname "$0")"
APP=build/NotchBox.app
rm -rf build && mkdir -p $APP/Contents/MacOS
python3 gen-nano-card.py
mkdir -p $APP/Contents/Resources && cp brothers-in-arms.png tray-port/tray-page.html nano-card.html design-page.html folder-page.html scripts/combine_html.py scripts/unwrap_html.py AppIcon.icns $APP/Contents/Resources/
swiftc -O -o $APP/Contents/MacOS/NotchBox Sources/*.swift
cat > $APP/Contents/Info.plist <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleName</key><string>NotchBox</string>
<key>CFBundleIdentifier</key><string>local.notchbox</string>
<key>CFBundleExecutable</key><string>NotchBox</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleIconFile</key><string>AppIcon</string>
<key>LSUIElement</key><true/>
<key>NSLocationWhenInUseUsageDescription</key><string>NotchBox shows the name of the Wi-Fi network you are connected to. macOS requires Location access to read it. Your location is never used or stored.</string>
<key>NSLocationUsageDescription</key><string>NotchBox shows the name of the Wi-Fi network you are connected to. macOS requires Location access to read it. Your location is never used or stored.</string>
<key>NSBluetoothAlwaysUsageDescription</key><string>NotchBox reads your AirPods battery levels and updates them when they connect.</string>
<key>NSAppleEventsUsageDescription</key><string>NotchBox shows and controls what Spotify is playing.</string>
</dict></plist>
PL
# Sign with the stable "NotchBox Dev" identity if present (run scripts/make-signing-cert once); otherwise ad-hoc.
if security find-identity -p codesigning 2>/dev/null | grep -q "NotchBox Dev"; then
  codesign --force --sign "NotchBox Dev" $APP >/dev/null 2>&1 || { echo "signing with NotchBox Dev failed, using ad-hoc"; codesign --force --sign - -r='designated => identifier "local.notchbox"' $APP >/dev/null 2>&1 || true; }
else
  codesign --force --sign - -r='designated => identifier "local.notchbox"' $APP >/dev/null 2>&1 || true
fi
echo "built $APP"
