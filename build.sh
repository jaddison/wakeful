#!/bin/bash
# Builds build/Stay Awake.app, signed for this Mac only.
set -euo pipefail
cd "$(dirname "$0")"

# Command Line Tools alone lack the SwiftUI macro plugins.
if [[ -z "${DEVELOPER_DIR:-}" && -d /Applications/Xcode.app ]]; then
    export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi

swift build -c release

APP="build/Stay Awake.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp .build/release/StayAwake "$APP/Contents/MacOS/"
cp Resources/Info.plist "$APP/Contents/"
codesign --force --sign - "$APP"

echo "Built $APP"
