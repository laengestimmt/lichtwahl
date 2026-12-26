#!/bin/bash
set -eu
cd "$(dirname "$0")"
stage=$(mktemp -d)
app="$stage/Lichtwahl.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
swiftc -swift-version 5 -O -target "$(uname -m)-apple-macosx14.0" -module-cache-path "${TMPDIR:-/tmp}/LichtwahlSwiftCache" Preview.swift Dates.swift History.swift Library.swift App.swift -o "$app/Contents/MacOS/Lichtwahl"
swiftc -parse-as-library -O -module-cache-path "${TMPDIR:-/tmp}/LichtwahlSwiftCache" Mount.swift -o "$app/Contents/MacOS/LichtwahlMount"
codesign --force --sign - "$app/Contents/MacOS/LichtwahlMount"
cp Info.plist "$app/Contents/"
if [ -f Lichtwahl.icns ]; then cp Lichtwahl.icns "$app/Contents/Resources/"; fi
codesign --force --sign - "$app"
codesign --verify --strict "$app"
ditto --noextattr "$app" "../Lichtwahl.app"
codesign --verify "../Lichtwahl.app"
