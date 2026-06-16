#!/bin/bash
# Build script for systems WITH Xcode.app installed
# Requires: Xcode.app in /Applications, or xcode-select pointing to Xcode
set -e

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_DIR"

echo "=== Checking Xcode ==="
if ! xcodebuild -version &>/dev/null; then
    echo "ERROR: Xcode not found."
    echo "Install Xcode from the Mac App Store:"
    echo "  https://apps.apple.com/app/xcode/id497799835"
    echo ""
    echo "After installing, run:"
    echo "  sudo xcode-select --switch /Applications/Xcode.app/Contents/Developer"
    exit 1
fi
xcodebuild -version

echo ""
echo "=== Building Pomodoro ==="
swift build -c release --disable-sandbox

echo ""
echo "=== Creating .app bundle ==="
BUILD_DIR="$PROJECT_DIR/.build"
APP_NAME="Pomodoro"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"

rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

cp "$BUILD_DIR/release/$APP_NAME" "$APP_BUNDLE/Contents/MacOS/"
cp "$PROJECT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/"

if [ -f "$PROJECT_DIR/Resources/Pomodoro.icns" ]; then
    cp "$PROJECT_DIR/Resources/Pomodoro.icns" "$APP_BUNDLE/Contents/Resources/"
    /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string Pomodoro" "$APP_BUNDLE/Contents/Info.plist" 2>/dev/null || \
    /usr/libexec/PlistBuddy -c "Set :CFBundleIconFile Pomodoro" "$APP_BUNDLE/Contents/Info.plist"
fi

codesign --force --deep --sign - "$APP_BUNDLE" 2>/dev/null || true

echo ""
echo "=== App bundle: $APP_BUNDLE ==="
echo "=== Run: open $APP_BUNDLE ==="

echo ""
echo "=== Creating DMG ==="
DMG_PATH="$PROJECT_DIR/Pomodoro-1.0.dmg"
rm -f "$DMG_PATH"

if command -v create-dmg &>/dev/null; then
    TMP_DMG="$PROJECT_DIR/.build/dmg-staging"
    rm -rf "$TMP_DMG"
    mkdir -p "$TMP_DMG"
    cp -R "$APP_BUNDLE" "$TMP_DMG/"
    ln -s /Applications "$TMP_DMG/Applications"
    create-dmg \
        --volname "Pomodoro" \
        --window-pos 200 120 \
        --window-size 500 320 \
        --icon-size 100 \
        --icon "Pomodoro.app" 125 160 \
        --icon "Applications" 375 160 \
        --app-drop-link 375 160 \
        --hide-extension "Pomodoro.app" \
        "$DMG_PATH" "$TMP_DMG"
    rm -rf "$TMP_DMG"
else
    mkdir -p /tmp/pomodoro-dmg
    cp -R "$APP_BUNDLE" /tmp/pomodoro-dmg/
    ln -sf /Applications /tmp/pomodoro-dmg/Applications
    hdiutil create -fs HFS+ -volname "Pomodoro" -srcfolder /tmp/pomodoro-dmg "$DMG_PATH"
    rm -rf /tmp/pomodoro-dmg
    echo "NOTE: Install 'create-dmg' for polished DMG: brew install create-dmg"
fi

echo ""
echo "=== DMG: $DMG_PATH ==="
ls -lh "$DMG_PATH"
echo ""
echo "=== BUILD COMPLETE ==="
echo "App:  $APP_BUNDLE"
echo "DMG:  $DMG_PATH"
echo "Run:  open $DMG_PATH    # mount and install"
