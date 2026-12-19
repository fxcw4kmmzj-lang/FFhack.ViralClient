#!/usr/bin/env bash
# usage: patch_ff.sh <input.ipa> <output.ipa>
set -euo pipefail
IN=$1; OUT=$2
W=$(mktemp -d); unzip -q "$IN" -d "$W"
APP=$(find "$W/Payload" -maxdepth 1 -name '*.app' | head -1)
BIN="$APP/$(/usr/libexec/PlistBuddy -c 'Print CFBundleExecutable' "$APP/Info.plist")"
mkdir -p "$APP/Frameworks"
cp FreeFireHack/Payload/build/Hook.dylib "$APP/Frameworks/Hook.dylib"
chmod 755 "$APP/Frameworks/Hook.dylib"
# Load the dylib by absolute path inside the bundle. @rpath/Hook.dylib + --weak
# silently did nothing, because the Free Fire binary has no LC_RPATH pointing
# at Frameworks/ and a weak load is ignored when it cannot be found.
install_name_tool -change '@rpath/Hook.dylib' '@executable_path/Frameworks/Hook.dylib' "$BIN" 2>/dev/null || true
insert_dylib --inplace --strip-codesig '@executable_path/Frameworks/Hook.dylib' "$BIN"
install_name_tool -add_rpath '@executable_path/Frameworks' "$BIN" 2>/dev/null || true

# verify the dylib really is in the load commands, fail the build if not
otool -L "$BIN" | grep -q 'Hook.dylib' || { echo "ERROR: Hook.dylib not linked into binary"; exit 1; }
echo "load commands:"; otool -L "$BIN" | grep -i hook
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
