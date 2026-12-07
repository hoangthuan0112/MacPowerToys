#!/bin/bash
# Builds "Mac PowerToys Dev" (PhotonixEdition/project.dev.yml), installs it in
# /Applications beside the release and opens it.
#
#   Scripts/dev.sh             Debug build
#   Scripts/dev.sh --release   Release build (optimized, as users get it)
#
# The development build has its own bundle identifier, settings and menu bar
# icon (a hammer), and no Sparkle. It quits the release while it runs, since
# both would handle the same keystrokes; open the release again when done.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PHOTONIX="$ROOT/PhotonixEdition"
CONFIG=Debug
case "${1:-}" in
    --release) CONFIG=Release ;;
    "") ;;
    -h|--help) sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 2 ;;
esac

[ -d "$PHOTONIX" ] || { echo "error: PhotonixEdition/ is not checked out." >&2; exit 1; }

echo "==> Building Mac PowerToys Dev ($CONFIG)"
cd "$PHOTONIX"
xcodegen generate --quiet --spec project.dev.yml
LOG="$PHOTONIX/build/dev-build.log"
mkdir -p "$PHOTONIX/build"
if ! xcodebuild -project MacPowerToysDev.xcodeproj -scheme MacPowerToys -configuration "$CONFIG" \
        -derivedDataPath build/DerivedData-Dev build >"$LOG" 2>&1; then
    grep -E "error:" "$LOG" | sort -u | head -20
    echo "error: build failed, full log in $LOG" >&2
    exit 1
fi

APP="$PHOTONIX/build/DerivedData-Dev/Build/Products/$CONFIG/MacPowerToys Dev.app"
DEST="/Applications/MacPowerToys Dev.app"

echo "==> Installing in $DEST"
osascript -e 'quit app id "com.macpowertoys.app.dev"' >/dev/null 2>&1 || true
osascript -e 'quit app id "com.macpowertoys.app"' >/dev/null 2>&1 || true
sleep 1
rm -rf "$DEST"
ditto "$APP" "$DEST"
# Through LaunchServices, so macOS asks for permissions on behalf of the app itself.
open "$DEST"
echo "Mac PowerToys Dev $(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$DEST/Contents/Info.plist") is running."
echo "The release was quit; open it again with: open -b com.macpowertoys.app"
