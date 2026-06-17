#!/bin/bash
# Build Pomodoro app using only Command Line Tools (no Xcode required)
set -e

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_DIR"

SDK="/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk"
FW="$SDK/System/Library/Frameworks"
BUILD_DIR="$PROJECT_DIR/.build"
APP_NAME="Pomodoro"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"

echo "=== Building $APP_NAME ==="

rm -rf "$BUILD_DIR/module-cache"
mkdir -p "$BUILD_DIR/release" "$BUILD_DIR/module-cache"

swiftc \
    -sdk "$SDK" \
    -target x86_64-apple-macosx13.0 \
    -F "$FW" \
    -framework AppKit \
    -framework Combine \
    -framework UserNotifications \
    -framework AVFoundation \
    -module-cache-path "$BUILD_DIR/module-cache" \
    Sources/Pomodoro/*.swift \
    -o "$BUILD_DIR/release/$APP_NAME"

echo "=== Binary: $BUILD_DIR/release/$APP_NAME ==="

echo "=== Creating .app bundle ==="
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

echo "=== App bundle: $APP_BUNDLE ==="
echo "Run: open $APP_BUNDLE"
