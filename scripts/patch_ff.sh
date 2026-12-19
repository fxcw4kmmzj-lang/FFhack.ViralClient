#!/usr/bin/env bash
set -euo pipefail
IN=$1; OUT=$2
W=$(mktemp -d)
unzip -q "$IN" -d "$W"
APP=$(find "$W/Payload" -maxdepth 1 -name '*.app' | head -1)
BIN="$APP/$(/usr/libexec/PlistBuddy -c 'Print CFBundleExecutable' "$APP/Info.plist")"

mkdir -p "$APP/Frameworks"
cp FreeFireHack/Payload/build/Hook.dylib "$APP/Frameworks/Hook.dylib"
chmod 755 "$APP/Frameworks/Hook.dylib"

# Ensure rpath is set so @executable_path/Frameworks resolves correctly
install_name_tool -add_rpath '@executable_path/Frameworks' "$BIN" 2>/dev/null || true

# Inject the load command
if command -v insert_dylib &> /dev/null; then
    insert_dylib --inplace --strip-codesig '@executable_path/Frameworks/Hook.dylib' "$BIN"
elif command -v optool &> /dev/null; then
    optool install -c load -p "@executable_path/Frameworks/Hook.dylib" -t "$BIN"
else
    echo "ERROR: Please install 'insert_dylib' or 'optool' to patch the binary."
    exit 1
fi

# Verify injection
otool -L "$BIN" | grep -q 'Hook.dylib' || { echo "ERROR: Hook.dylib not linked into binary"; exit 1; }
echo "load commands verified:"; otool -L "$BIN" | grep -i hook

ENT=FreeFireHack/Payload/ffhack.entitlements
codesign -f -s - --entitlements "$ENT" "$APP/Frameworks/Hook.dylib"

# Re-sign all nested binaries
find "$APP" -type f -perm +111 -print0 | while IFS= read -r -d '' f; do
  codesign -f -s - "$f" 2>/dev/null || true
done

# Final app signing
codesign -f -s - --entitlements "$ENT" "$APP"
rm -rf "$APP/_CodeSignature" "$APP/SC_Info"

mkdir -p "$(dirname "$OUT")"
(cd "$W" && zip -qry "$OLDPWD/$OUT" Payload)
echo "successfully patched: $OUT"
