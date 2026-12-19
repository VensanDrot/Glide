#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' Info.plist)
name="Glide-${version}-arm64.dmg"
mkdir -p .build
stage=$(mktemp -d "$PWD/.build/Glide-stage.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
export DEST="$stage/Glide.app"
export MODE=-O
export GLIDE_SIGN_IDENTITY=-
./build.sh
./verify.sh
ln -s /Applications "$stage/Applications"
hdiutil create -quiet -ov -volname Glide -fs HFS+ -format UDZO -srcfolder "$stage" ".build/$name"
cd .build
hdiutil verify "$name"
shasum -a 256 "$name" > "$name.sha256"
cat "$name.sha256"
