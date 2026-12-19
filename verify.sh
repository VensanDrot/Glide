#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=${DEST:-.build/Glide.app}
bin="$app/Contents/MacOS/Glide"
helper="$app/Contents/Helpers/GlideShortcutGuard"
codesign --verify --strict --deep --verbose=2 "$app"
otool -L "$bin"
if nm -u "$bin" "$helper" | grep -Ei '(_socket$|_connect$|_sendto$|URLSession|NSURLConnection|CFHTTP|NWConnection|IOHIDManager)'; then
    echo "Review unexpected imports above."
    exit 1
fi
echo "No matching direct network or HID manager imports."
echo "Expected for the optional Command-Tab filter in CommandTab.swift:"
nm -u "$bin" | grep CGEventTapCreate
shasum -a 256 "$bin" "$helper"
