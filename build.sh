#!/bin/zsh
# Builds build/GreenMax.app (Apple silicon + Intel) and build/GreenMax.zip.
set -euo pipefail
cd "$(dirname "$0")"

APP=build/GreenMax.app
rm -rf "$APP" build/GreenMax.zip
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/obj
cp Info.plist "$APP/Contents/Info.plist"
cp assets/GreenMax.icns "$APP/Contents/Resources/"
cp LICENSE "$APP/Contents/Resources/"

pids=()
for arch in arm64 x86_64; do
  swiftc -O -swift-version 5 \
    -target $arch-apple-macos13.0 \
    -framework Cocoa -framework ApplicationServices -framework ServiceManagement \
    -o build/obj/GreenMax-$arch main.swift Swipe.swift &
  pids+=($!)
done
for pid in $pids; do wait $pid; done
lipo -create build/obj/GreenMax-arm64 build/obj/GreenMax-x86_64 -output "$APP/Contents/MacOS/GreenMax"

codesign --force --sign - "$APP"
ditto -c -k --keepParent "$APP" build/GreenMax.zip
echo "Built $APP and build/GreenMax.zip"
