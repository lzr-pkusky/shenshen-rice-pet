#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
root="$(cd .. && pwd)"
build="$root/build"
app="$build/深深.app/Contents"
mkdir -p "$app/MacOS" "$app/Resources" "$build/swift-cache"
cp Info.plist "$app/"
cp assets/Shenshen.icns "$app/Resources/"
python3 ../scripts/build_preview.py "$app/Resources/companion.html"
for arch in arm64 x86_64; do
  xcrun swiftc -O -target "${arch}-apple-macos12.0" -module-cache-path "$build/swift-cache" \
    -file-prefix-map "$root=." -framework Cocoa -framework WebKit \
    Monitor.swift main.swift -o "$build/Shenshen-$arch"
done
xcrun lipo -create "$build/Shenshen-arm64" "$build/Shenshen-x86_64" -output "$app/MacOS/Shenshen"
/usr/bin/codesign --force --sign - "$build/深深.app"
/usr/bin/codesign --verify --strict "$build/深深.app"
echo "$build/深深.app"
