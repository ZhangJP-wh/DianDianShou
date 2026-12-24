#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app=build/点点收.app
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" build/AppIcon.iconset
export CLANG_MODULE_CACHE_PATH="$PWD/build/cache"
resize_icon() {
    sips -z "$1" "$1" AppIcon.png --out "$2" >/dev/null
}
for size in 16 32 128 256 512; do
    base="build/AppIcon.iconset/icon_${size}x${size}"
    resize_icon "$size" "$base.png"
    resize_icon "$((size*2))" "$base@2x.png"
done
resize_icon 18 "$app/Contents/Resources/StatusIcon.png"
resize_icon 36 "$app/Contents/Resources/StatusIcon@2x.png"
iconutil -c icns build/AppIcon.iconset -o "$app/Contents/Resources/AppIcon.icns"
cp Info.plist "$app/Contents/"
swiftc main.swift Settings.swift -o "$app/Contents/MacOS/DockToggle"
codesign --force --sign - "$app"
codesign --verify --strict "$app"
"$app/Contents/MacOS/DockToggle" --test
