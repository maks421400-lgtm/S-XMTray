#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
dest=build/mac
app="$dest/S-XMTray.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources/ru.lproj" out
cp macos/Info.plist "$app/Contents/"
cp LICENSE THIRD_PARTY_NOTICES.md "$app/Contents/Resources/"
cp macos/InfoPlist.strings "$app/Contents/Resources/ru.lproj/"
flags=(-arch arm64 -std=c++17 -mmacosx-version-min=13.0 -Os -Wall)
for test in protocol feature; do
    clang++ "${flags[@]}" "tests/${test}_tests.cpp" -o "$dest/$test-tests"
    "$dest/$test-tests"
done
clang++ "${flags[@]}" -c src/bluetooth.cpp -o "$dest/bluetooth.o"
clang++ "${flags[@]}" -fobjc-arc -c macos/Bridge.mm -o "$dest/Bridge.o"
swiftc -Osize -whole-module-optimization -target arm64-apple-macos13 -import-objc-header macos/Bridge.h \
    macos/*.swift "$dest/Bridge.o" "$dest/bluetooth.o" -lc++ -framework IOBluetooth \
    -o "$app/Contents/MacOS/S-XMTray"
strip -x "$app/Contents/MacOS/S-XMTray"
swift tools/mac-icon.swift
iconutil -c icns "$dest/AppIcon.iconset" -o "$app/Contents/Resources/AppIcon.icns"
codesign --force -s - "$app"
codesign --verify --strict "$app"
version=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' macos/Info.plist)
archive="S-XMTray-v$version-macos-arm64.zip"
ditto -c -k --keepParent --norsrc "$app" "out/$archive"
(cd out && shasum -a 256 "$archive" > "$archive.sha256")
