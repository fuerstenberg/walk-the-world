#!/bin/zsh
# Baut die App und startet sie. Argumente gehen an die App, z. B. --simulate
set -e
cd "${0:A:h}"
xcodegen generate -q
xcodebuild -scheme WalkTheWorld -destination 'platform=macOS' -derivedDataPath build/DD build -quiet
# Neues Änderungsdatum, sonst zeigt das Dock nach einem Icon-Wechsel noch das alte Bild.
touch build/DD/Build/Products/Debug/WalkTheWorld.app
# Zwei Instanzen würden denselben Lauf doppelt zählen.
if pgrep -qf "WalkTheWorld.app/Contents/MacOS"; then echo "Walk the World läuft noch – bitte erst beenden."; exit 1; fi
open build/DD/Build/Products/Debug/WalkTheWorld.app --args "$@"
