#!/bin/bash
set -euo pipefail
PACKAGE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(dirname "$PACKAGE")"
DEST="${MAHDI_INSTALL_DIR:-$ROOT/dist}"
NAME="${MAHDI_NAME:-Mahdi}"
APP="$DEST/$NAME.app"
swift build -c release --product Mahdi --package-path "$PACKAGE"
BIN_DIR="$(swift build -c release --show-bin-path --package-path "$PACKAGE")"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Mahdi" "$APP/Contents/MacOS/Mahdi"
cp "$PACKAGE/Assets/Mahdi.icns" "$APP/Contents/Resources/Mahdi.icns"
cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>Mahdi</string>
<key>CFBundleIdentifier</key><string>local.kaushal.secondbrainlaps</string>
<key>CFBundleName</key><string>$NAME</string>
<key>CFBundleDisplayName</key><string>$NAME</string>
<key>CFBundleIconFile</key><string>Mahdi.icns</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>4</string>
<key>CFBundleShortVersionString</key><string>0.1.0</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>NSHighResolutionCapable</key><true/>
</dict></plist>
PLIST
codesign --force --deep --sign - "$APP"
ditto -c -k --sequesterRsrc --keepParent "$APP" "$DEST/$NAME.zip"
printf 'Built %s\n' "$APP"
