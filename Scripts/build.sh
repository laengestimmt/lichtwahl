#!/bin/bash
set -eu
cd "$(dirname "$0")/.."
xcodebuild -project Lichtwahl.xcodeproj -scheme Lichtwahl -configuration Release \
  -derivedDataPath "$PWD/build" -destination 'platform=macOS' build
codesign --verify --strict --deep build/Build/Products/Release/Lichtwahl.app
