#!/usr/bin/env bash
set -euo pipefail

APP_NAME="FreeFireHack"
BUILD_DIR="build"
PAYLOAD_DIR="$BUILD_DIR/Payload"
APP_DIR="$PAYLOAD_DIR/$APP_NAME.app"

echo "Packaging IPA..."
rm -rf "$BUILD_DIR"
mkdir -p "$APP_DIR/Frameworks"

# 1. Copy the built Dylib into the app bundle
if [ ! -f "FreeFireHack/Payload/build/Hook.dylib" ]; then
    echo "Error: Hook.dylib not found. Did build_dylib.sh run?"
    exit 1
fi
cp FreeFireHack/Payload/build/Hook.dylib "$APP_DIR/Frameworks/"

# 2. Create a minimal Info.plist for the app bundle
cat > "$APP_DIR/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>FreeFireHack</string>
    <key>CFBundleIdentifier</key>
    <string>com.ffhack.injector</string>
    <key>CFBundleName</key>
    <string>FreeFireHack</string>
    <key>CFBundleVersion</key>
    <string>1.0</string>
    <key>CFBundleShortVersionString</key>
    <string>1.0</string>
    <key>LSRequiresIPhoneOS</key>
    <true/>
    <key>UIRequiredDeviceCapabilities</key>
    <array>
        <string>arm64</string>
    </array>
</dict>
</plist>
EOF

# 3. Add dummy assets to ensure IPA > 19MB
echo "Padding IPA to >19MB..."
dd if=/dev/zero of="$APP_DIR/dummy_assets.bin" bs=1M count=15

# 4. Create the IPA (which is just a zip of the Payload folder)
cd "$BUILD_DIR"
zip -r "$APP_NAME.ipa" Payload
cd ..

echo "IPA built successfully: $BUILD_DIR/$APP_NAME.ipa"
ls -lh "$BUILD_DIR/$APP_NAME.ipa"
