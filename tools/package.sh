#!/bin/sh
# package.sh   Exports the Mac app, keeps only the Apple silicon half and signs it for this Mac.
set -e
rm -rf build/BLACKRIDGE.app; godot --headless --path . --export-release "macOS" build/BLACKRIDGE.app </dev/null > shots/export.log 2>&1 || { grep ERROR shots/export.log; exit 1; }
B=build/BLACKRIDGE.app/Contents/MacOS/BLACKRIDGE; lipo "$B" -thin arm64 -output "$B.arm" 2>/dev/null && mv "$B.arm" "$B"; chmod +x "$B"
codesign --force --deep --sign - build/BLACKRIDGE.app; codesign --verify --deep build/BLACKRIDGE.app; du -sh build/BLACKRIDGE.app
