#!/bin/bash
set -e

# Baut MultiPaster.app aus main.swift
APP_NAME="MultiPaster"
DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$DIR/build"
APP="$BUILD_DIR/$APP_NAME.app"
CONTENTS="$APP/Contents"

echo "🔨 Baue $APP_NAME.app ..."
rm -rf "$APP"
mkdir -p "$CONTENTS/MacOS"

# Info.plist (LSUIElement = kein Dock-Icon)
cat > "$CONTENTS/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>$APP_NAME</string>
    <key>CFBundleExecutable</key><string>$APP_NAME</string>
    <key>CFBundleIdentifier</key><string>com.local.$APP_NAME</string>
    <key>CFBundleVersion</key><string>1.0</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>LSUIElement</key><true/>
    <key>LSMinimumSystemVersion</key><string>11.0</string>
</dict>
</plist>
PLIST

# Kompilieren
swiftc -O "$DIR/main.swift" -o "$CONTENTS/MacOS/$APP_NAME" \
    -framework Cocoa -framework Carbon

# Ad-hoc signieren, damit die Berechtigung dauerhaft haftet
codesign --force --deep --sign - "$APP" 2>/dev/null || true

echo "✅ Fertig: $APP"
echo ""
echo "Starten mit:  open \"$APP\""
