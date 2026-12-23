#!/bin/bash
# Builds build/TouchBarCat.app from the files in Sources/.
# Run it with:  ./build.sh
set -euo pipefail
cd "$(dirname "$0")"

APP="build/TouchBarCat.app"
SOURCES=(Sources/*.swift)

rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/obj

# Apple Silicon build (always).
swiftc -O -swift-version 5 -target arm64-apple-macos12.0 "${SOURCES[@]}" -o build/obj/TouchBarCat-arm64
BINARIES=(build/obj/TouchBarCat-arm64)

# Intel build too, if this Xcode can still make one (older Touch Bar MacBook Pros are Intel).
if swiftc -O -swift-version 5 -target x86_64-apple-macos12.0 "${SOURCES[@]}" -o build/obj/TouchBarCat-x86_64 2>/dev/null; then
  BINARIES+=(build/obj/TouchBarCat-x86_64)
else
  echo "Note: Intel build skipped; the app will run on Apple Silicon Macs only."
fi

lipo -create "${BINARIES[@]}" -output "$APP/Contents/MacOS/TouchBarCat"
cp Info.plist "$APP/Contents/Info.plist"
cp icon/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"
echo "Built $APP ($(lipo -archs "$APP/Contents/MacOS/TouchBarCat"))"
