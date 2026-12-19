#!/usr/bin/env bash
set -euo pipefail
SDK=$(xcrun --sdk iphoneos --show-sdk-path)
mkdir -p FreeFireHack/Payload/build
clang++ -dynamiclib -arch arm64 -miphoneos-version-min=15.0 \
  -isysroot "$SDK" -std=c++17 -fobjc-arc -O2 \
  -fvisibility=hidden -DNDEBUG \
  -framework Foundation -framework UIKit -framework QuartzCore \
  -framework CoreGraphics -framework IOKit -framework Metal \
  -framework CoreVideo -framework Accelerate -framework CoreImage \
  -install_name @rpath/Hook.dylib \
  -o FreeFireHack/Payload/build/Hook.dylib \
  FreeFireHack/Payload/Hook.mm \
  FreeFireHack/Payload/Config.mm \
  FreeFireHack/Payload/esp.mm \
  FreeFireHack/Payload/Aimbot.mm \
  FreeFireHack/Payload/Aimbot.cpp \
  FreeFireHack/Payload/Overlay.mm
strip -x FreeFireHack/Payload/build/Hook.dylib
echo "built: $(ls -lh FreeFireHack/Payload/build/Hook.dylib)"
