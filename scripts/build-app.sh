#!/bin/bash
set -e

PROJECT_DIR="/Users/huanggang/pomodoro-app"
BUILD_DIR="$PROJECT_DIR/.build"
APP_NAME="Pomodoro"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"

echo "=== Building Swift binary ==="
cd "$PROJECT_DIR"
swift build -c release --disable-sandbox 2>&1 || {
    echo "WARNING: swift build failed (likely missing Xcode SDK)"
    echo "Trying with xcodebuild if available..."
    exit 1
}

echo "=== Creating .app bundle ==="
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"

# Copy binary
cp "$BUILD_DIR/release/$APP_NAME" "$APP_BUNDLE/Contents/MacOS/"

# Copy Info.plist
cp "$PROJECT_DIR/Resources/Info.plist" "$APP_BUNDLE/Contents/"

# Copy icon
if [ -f "$PROJECT_DIR/Resources/Pomodoro.icns" ]; then
    cp "$PROJECT_DIR/Resources/Pomodoro.icns" "$APP_BUNDLE/Contents/Resources/"
    /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string Pomodoro" "$APP_BUNDLE/Contents/Info.plist" 2>/dev/null || \
    /usr/libexec/PlistBuddy -c "Set :CFBundleIconFile Pomodoro" "$APP_BUNDLE/Contents/Info.plist"
fi

# Sign with ad-hoc signature (for local use)
codesign --force --deep --sign - "$APP_BUNDLE" 2>/dev/null || true

echo "=== App bundle created at $APP_BUNDLE ==="
