#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=${DEST:-.build/Glide.app}
if [[ "${MODE:-}" == *-DREVIEW* ]]; then
    GLIDE_SIGN_IDENTITY=-
else
    GLIDE_SIGN_IDENTITY=${GLIDE_SIGN_IDENTITY:--}
fi
mkdir -p "$app/Contents/"{MacOS,Resources,Helpers}
cp Info.plist "$app/Contents/"
cp LICENSE "$app/Contents/Resources/LICENSE"
swift Tools/Icon.swift
iconutil -c icns .build/Glide.iconset -o "$app/Contents/Resources/Glide.icns"
helper="$app/Contents/Helpers/GlideShortcutGuard"
clang -O2 -target arm64-apple-macos14.0 Tools/ShortcutGuard.c -framework CoreGraphics -o "$helper"
codesign --force --sign "$GLIDE_SIGN_IDENTITY" --options runtime "$helper"
swiftc -swift-version 5 ${MODE:--O} -target arm64-apple-macos14.0 *.swift -o "$app/Contents/MacOS/Glide"
codesign --force --sign "$GLIDE_SIGN_IDENTITY" --options runtime "$app"
codesign --verify --strict "$app"
