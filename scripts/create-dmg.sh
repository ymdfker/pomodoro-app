#!/bin/bash
set -e

PROJECT_DIR="/Users/huanggang/pomodoro-app"
APP_BUNDLE="$PROJECT_DIR/.build/Pomodoro.app"
DMG_PATH="$PROJECT_DIR/Pomodoro-1.0.dmg"

if [ ! -d "$APP_BUNDLE" ]; then
    echo "ERROR: .app bundle not found at $APP_BUNDLE"
    echo "Run scripts/build-app.sh first"
    exit 1
fi

echo "=== Creating DMG ==="
rm -f "$DMG_PATH"

if command -v create-dmg &> /dev/null; then
    TMP_DMG_DIR="$PROJECT_DIR/.build/dmg-staging"
    rm -rf "$TMP_DMG_DIR"
    mkdir -p "$TMP_DMG_DIR"
    cp -R "$APP_BUNDLE" "$TMP_DMG_DIR/"
    ln -s /Applications "$TMP_DMG_DIR/Applications"

    create-dmg \
        --volname "Pomodoro" \
        --window-pos 200 120 \
        --window-size 500 320 \
        --icon-size 100 \
        --icon "Pomodoro.app" 125 160 \
        --icon "Applications" 375 160 \
        --app-drop-link 375 160 \
        --hide-extension "Pomodoro.app" \
        "$DMG_PATH" \
        "$TMP_DMG_DIR"

    rm -rf "$TMP_DMG_DIR"
else
    # Fallback: manual DMG with hdiutil
    TMP_DMG="$PROJECT_DIR/.build/tmp.dmg"
    TMP_MOUNT="$PROJECT_DIR/.build/mount"
    rm -rf "$TMP_MOUNT" "$TMP_DMG"

    # Create a temporary directory for DMG contents
    mkdir -p "$TMP_MOUNT"
    cp -R "$APP_BUNDLE" "$TMP_MOUNT/"
    ln -s /Applications "$TMP_MOUNT/Applications"

    hdiutil create -fs HFS+ -volname "Pomodoro" -srcfolder "$TMP_MOUNT" "$DMG_PATH"
    rm -rf "$TMP_MOUNT"
fi

echo "=== DMG created at $DMG_PATH ==="
ls -lh "$DMG_PATH"
