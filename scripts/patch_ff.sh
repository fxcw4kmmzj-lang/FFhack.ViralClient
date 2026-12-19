#!/usr/bin/env bash
# usage: patch_ff.sh <input.ipa> <output.ipa>
set -euo pipefail
IN=$1; OUT=$2
W=$(mktemp -d); unzip -q "$IN" -d "$W"
APP=$(find "$W/Payload" -maxdepth 1 -name '*.app' | head -1)
BIN="$APP/$(/usr/libexec/PlistBuddy -c 'Print CFBundleExecutable' "$APP/Info.plist")"
mkdir -p "$APP/Frameworks"
cp FreeFireHack/Payload/build/Hook.dylib "$APP/Frameworks/Hook.dylib"
insert_dylib --inplace --weak --strip-codesig '@rpath/Hook.dylib' "$BIN"
ENT=FreeFireHack/Payload/ffhack.entitlements
codesign -f -s - --entitlements "$ENT" "$APP/Frameworks/Hook.dylib"
# re-sign every nested binary, deepest first
find "$APP" -type f -perm +111 -print0 | while IFS= read -r -d '' f; do
  codesign -f -s - "$f" 2>/dev/null || true
done
codesign -f -s - --entitlements "$ENT" "$APP"
rm -rf "$APP/_CodeSignature" "$APP/SC_Info"
mkdir -p "$(dirname "$OUT")"
(cd "$W" && zip -qry "$OLDPWD/$OUT" Payload)
echo "patched: $OUT"
