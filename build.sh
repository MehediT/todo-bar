#!/bin/bash
set -euo pipefail

cd "$(dirname "${BASH_SOURCE[0]}")"

APP="Todo Bar.app"
INSTALL_DIR="$HOME/Applications"

swift build -c release

ICONSET=".build/AppIcon.iconset"
rm -rf "$ICONSET"
swiftc Sources/CheckedTodoIcon.swift Scripts/GenerateIcon/main.swift -o .build/generate-icon
.build/generate-icon "$ICONSET"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp "$(swift build -c release --show-bin-path)/TodoBar" "$APP/Contents/MacOS/TodoBar"

# A stable identity lets the Keychain recognize the app after a rebuild; ad hoc signing does not.
IDENTITY="$(security find-identity -v -p codesigning | awk '/[0-9]+\)/ { print $2; exit }')"
codesign --force --sign "${IDENTITY:--}" "$APP"

mkdir -p "$INSTALL_DIR"
rm -rf "${INSTALL_DIR:?}/$APP"
cp -R "$APP" "$INSTALL_DIR/"
echo "Installed to $INSTALL_DIR/$APP"
