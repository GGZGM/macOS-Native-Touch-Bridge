#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
app="${1:?Pass a new app bundle path}"
identity="${2:?Pass a signing identity}"
mkdir "$app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
plutil -lint Info.plist
cp Info.plist "$app/Contents/"
cp AppIcon.icns "$app/Contents/Resources/"
cp ../AI_PROMPT.zh-CN.txt "$app/Contents/Resources/"
clang -O2 -Wall -Werror -fobjc-arc -mmacosx-version-min=27.0 -framework IOKit -framework AppKit -framework ServiceManagement main.m -o "$app/Contents/MacOS/CFPanelMenu"
codesign --sign "$identity" --options runtime --timestamp=none "$app"
codesign --verify --strict "$app"
