#!/bin/bash
# Builds Natya.app from the Swift package.
#   scripts/package.sh            release build into build/Natya.app
#   scripts/package.sh debug      debug build
set -euo pipefail
cd "$(dirname "$0")/.."

CONFIG="${1:-release}"
# Use the Command Line Tools unless a full Xcode with an accepted licence is selected.
if ! swiftc -version >/dev/null 2>&1; then
  export DEVELOPER_DIR=/Library/Developer/CommandLineTools
fi

swift build -c "$CONFIG"
BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"

APP=build/Natya.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Natya" "$APP/Contents/MacOS/Natya"
cp -R "$BIN_DIR/Natya_Natya.bundle" "$APP/Contents/Resources/"
cp Sources/Natya/Resources/Images/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp Info.plist "$APP/Contents/Info.plist"

# Sparkle, for app updates. Signed inside out: helpers first, then the app.
mkdir -p "$APP/Contents/Frameworks"
cp -R "$BIN_DIR/Sparkle.framework" "$APP/Contents/Frameworks/"
install_name_tool -add_rpath "@executable_path/../Frameworks" "$APP/Contents/MacOS/Natya" 2>/dev/null || true
SPK="$APP/Contents/Frameworks/Sparkle.framework/Versions/B"
for item in "$SPK/XPCServices/Installer.xpc" "$SPK/XPCServices/Downloader.xpc" "$SPK/Autoupdate" "$SPK/Updater.app" "$APP/Contents/Frameworks/Sparkle.framework"; do
  [ -e "$item" ] && codesign --force --sign - "$item"
done
codesign --force --sign - --entitlements Natya.entitlements "$APP"
echo "Built $APP"
