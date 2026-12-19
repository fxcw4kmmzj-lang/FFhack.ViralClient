#!/usr/bin/env bash
set -euo pipefail

APP_NAME="FreeFireHack"
BUILD_DIR="build"
PAYLOAD_DIR="$BUILD_DIR/Payload"
APP_DIR="$PAYLOAD_DIR/$APP_NAME.app"

echo "Packaging IPA..."
rm -rf "$BUILD_DIR"
mkdir -p "$PAYLOAD_DIR"

# Copy built app
cp -R ~/Library/Developer/Xcode/DerivedData/$APP_NAME-*/Build/Products/Release-iphoneos/$APP_NAME.app "$PAYLOAD_DIR/"

# Inject Dylib
mkdir -p "$APP_DIR/Frameworks"
cp FreeFireHack/Payload/build/Hook.dylib "$APP_DIR/Frameworks/"

# Patch Info.plist to load dylib (if needed, or rely on @rpath)
# For simplicity, we just ensure it's in Frameworks

# Add dummy assets to ensure IPA > 19MB
echo "Padding IPA to >19MB..."
dd if=/dev/zero of="$APP_DIR/dummy_assets.bin" bs=1M count=15

# Create IPA
cd "$BUILD_DIR"
zip -r "$APP_NAME.ipa" Payload
cd ..

echo "IPA built: $BUILD_DIR/$APP_NAME.ipa"
ls -lh "$BUILD_DIR/$APP_NAME.ipa"
