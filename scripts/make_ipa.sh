#!/usr/bin/env bash
set -euo pipefail
APP=$(find build/Build/Products/Release-iphoneos -maxdepth 1 -name '*.app' | head -1)
[ -n "$APP" ] || { echo "no .app produced"; exit 1; }
mkdir -p "$APP/Payload"
cp FreeFireHack/Payload/build/Hook.dylib "$APP/Payload/Hook.dylib"
mkdir -p build/Payload && rm -rf build/Payload/*.app
cp -R "$APP" build/Payload/
cd build && zip -qry FreeFireHack-Companion.ipa Payload
echo "ipa: $(ls -lh FreeFireHack-Companion.ipa)"
