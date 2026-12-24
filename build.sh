#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=build/点点收.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" build/AppIcon.iconset
export CLANG_MODULE_CACHE_PATH="$PWD/build/cache"
cat Icon.swift tools/render.swift > build/render.swift
swift build/render.swift
iconutil -c icns build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
cp Info.plist "$app/Contents/"
swiftc main.swift Icon.swift -o "$app/Contents/MacOS/DockToggle"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
"$app/Contents/MacOS/DockToggle" --test
