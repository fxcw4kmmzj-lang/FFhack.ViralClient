#!/usr/bin/env bash
set -euo pipefail

APP_NAME="FreeFireHack"
BUILD_DIR="build"
DERIVED_DATA="$BUILD_DIR/DerivedData"
APP_BUNDLE="$DERIVED_DATA/Build/Products/Release-iphoneos/$APP_NAME.app"
PAYLOAD_DIR="$BUILD_DIR/Payload"
FINAL_APP_DIR="$PAYLOAD_DIR/$APP_NAME.app"

echo "Packaging IPA..."
rm -rf "$PAYLOAD_DIR"
mkdir -p "$FINAL_APP_DIR/Frameworks"

# 1. Verify the real app was built
if [ ! -d "$APP_BUNDLE" ]; then
    echo "ERROR: Real .app bundle not found at $APP_BUNDLE"
    echo "Did xcodebuild succeed?"
    exit 1
fi

# 2. Copy the REAL app bundle (preserves executable, entitlements, and signing structure)
echo "Copying app bundle..."
cp -R "$APP_BUNDLE/"* "$FINAL_APP_DIR/"

# 3. Inject the Dylib
if [ ! -f "FreeFireHack/Payload/build/Hook.dylib" ]; then
    echo "ERROR: Hook.dylib not found. Did build_dylib.sh run?"
    exit 1
fi
echo "Injecting Hook.dylib..."
cp FreeFireHack/Payload/build/Hook.dylib "$FINAL_APP_DIR/Frameworks/"

# 4. Add dummy assets to ensure IPA > 19MB (as requested)
echo "Padding IPA to >19MB..."
dd if=/dev/zero of="$FINAL_APP_DIR/dummy_assets.bin" bs=1M count=15

# 5. Create the IPA
echo "Creating IPA..."
cd "$BUILD_DIR"
zip -r "$APP_NAME.ipa" Payload
cd ..

echo "IPA built successfully: $BUILD_DIR/$APP_NAME.ipa"
ls -lh "$BUILD_DIR/$APP_NAME.ipa"
