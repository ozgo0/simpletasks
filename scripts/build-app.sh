#!/bin/bash
# Builds SimpleTasks.app into ./build.
#   scripts/build-app.sh            build only
#   scripts/build-app.sh --install  also replace /Applications/SimpleTasks.app and open it
set -euo pipefail
cd "$(dirname "$0")/.."

swift build -c release --product SimpleTasks
BIN="$(swift build -c release --show-bin-path)/SimpleTasks"

APP="build/SimpleTasks.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/SimpleTasks"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns" # regenerate with scripts/make-icon.sh
# Ad-hoc signature: enough to run on this Mac and to register launch at login.
codesign --force --sign - "$APP"
echo "Built $APP"

if [[ "${1:-}" == "--install" ]]; then
    # Quit any running copy (including one from `swift run`) so only one strip exists.
    pkill -x SimpleTasks || true
    sleep 1
    rm -rf /Applications/SimpleTasks.app
    cp -R "$APP" /Applications/
    touch /Applications/SimpleTasks.app # nudge Finder to show the current icon
    open /Applications/SimpleTasks.app
    echo "Installed and opened /Applications/SimpleTasks.app"
fi
