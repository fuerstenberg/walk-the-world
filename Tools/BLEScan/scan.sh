#!/bin/zsh
# Sucht das Walking Pad. Ohne Argument nur lauschen; mit --connect verbinden und Rohdaten mitschneiden.
set -e
cd "${0:A:h}"
swift build -q
APP=.build/BLEScan.app
LOG="$PWD/.build/scan.log"
mkdir -p $APP/Contents/MacOS
cp .build/debug/BLEScan $APP/Contents/MacOS/BLEScan
cat > $APP/Contents/Info.plist <<P
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>BLEScan</string>
<key>CFBundleIdentifier</key><string>biz.fuerstenberg.BLEScan</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>LSUIElement</key><true/>
<key>NSBluetoothAlwaysUsageDescription</key><string>Sucht dein Walking Pad, um das Bluetooth-Protokoll zu bestimmen.</string>
</dict></plist>
P
codesign -f -s - $APP 2>/dev/null
rm -f "$LOG"
open -n -g $APP --args "$@" "$LOG"
for i in {1..90}; do grep -q FERTIG "$LOG" 2>/dev/null && break; sleep 1; done
cat "$LOG"
