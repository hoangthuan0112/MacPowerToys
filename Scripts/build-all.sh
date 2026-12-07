#!/bin/bash
# Builds every edition of Mac PowerToys checked out here: the native edition,
# and when PhotonixEdition/ is present the Photonix edition twice, as the
# sandboxed App Store build and as the unsandboxed build for this Mac. Run it
# after pulling, so a change to the shared logic that breaks any of them shows
# up at once.
#
#   Scripts/build-all.sh [--pull] [--release] [--install]
#
#   --pull      git pull --ff-only in this repository (and PhotonixEdition/) first
#   --release   build the Release configuration (default: Debug)
#   --install   if everything built, put the app for this Mac in /Applications
#               and relaunch it: the Photonix unsandboxed build, or the native
#               edition without PhotonixEdition/ (the old copy goes to the Trash)
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PHOTONIX_EDITION="$ROOT/PhotonixEdition"
CONFIGURATION=Debug
PULL=false
INSTALL=false

for arg in "$@"; do
    case "$arg" in
        --pull) PULL=true ;;
        --release) CONFIGURATION=Release ;;
        --install) INSTALL=true ;;
        -h|--help) sed -n '2,14p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $arg" >&2; exit 2 ;;
    esac
done

command -v xcodegen >/dev/null || { echo "xcodegen is not installed (brew install xcodegen)" >&2; exit 1; }

if $PULL; then
    echo "==> Pulling MacPowerToys"
    git -C "$ROOT" pull --ff-only || exit 1
    if [ -d "$PHOTONIX_EDITION/.git" ]; then
        echo "==> Pulling PhotonixEdition"
        git -C "$PHOTONIX_EDITION" pull --ff-only || exit 1
    fi
fi

RESULTS=()
FAILED=0

INSTALL_APP=""

# build <name> <directory> <spec> <project name> <derived data folder> [extra xcodebuild arguments...]
# Sets BUILT_APP to the product.
build() {
    local name="$1" dir="$2" spec="$3" project="$4" derived="$5"
    shift 5
    local log="$dir/build/build-all-$project.log"
    BUILT_APP="$dir/build/$derived/Build/Products/$CONFIGURATION/MacPowerToys.app"
    mkdir -p "$dir/build"
    echo "==> Building $name ($CONFIGURATION)"
    if (cd "$dir" && xcodegen generate --quiet --spec "$spec" \
            && xcodebuild -project "$project.xcodeproj" -scheme MacPowerToys \
                -configuration "$CONFIGURATION" -derivedDataPath "build/$derived" "$@" build) >"$log" 2>&1; then
        RESULTS+=("✅ $name: $BUILT_APP")
    else
        FAILED=1
        RESULTS+=("❌ $name: failed, full log in $log")
        grep -E "error:" "$log" | sort -u | head -20
    fi
}

build "Native edition" "$ROOT" project.yml MacPowerToys DerivedData.noindex
INSTALL_APP="$BUILT_APP"

if [ -d "$PHOTONIX_EDITION" ]; then
    # Its UI library comes from a licensed package registry; see its README
    # for the one-time registry login.
    # It is sandboxed with an App Group, so it needs provisioning profiles,
    # which Xcode makes and renews for the Team in Config/Signing.local.xcconfig.
    build "Photonix edition, App Store" "$PHOTONIX_EDITION" project.yml MacPowerToys DerivedData.noindex -allowProvisioningUpdates
    # The same UI without the sandbox, so it keeps the keyboard remap: the one to use on this Mac.
    build "Photonix edition, this Mac" "$PHOTONIX_EDITION" project.direct.yml MacPowerToysDirect DerivedData-Direct.noindex
    INSTALL_APP="$BUILT_APP"
else
    RESULTS+=("⏭️  Photonix edition: not checked out, skipped")
fi

echo
printf '%s\n' "${RESULTS[@]}"

if $INSTALL; then
    if [ "$FAILED" -ne 0 ]; then
        echo "Not installing: a build failed." >&2
        exit 1
    fi
    TARGET=/Applications/MacPowerToys.app
    echo
    echo "==> Installing $INSTALL_APP"
    osascript -e 'quit app id "com.macpowertoys.app"' 2>/dev/null || true
    for _ in $(seq 20); do pgrep -x MacPowerToys >/dev/null || break; sleep 0.5; done
    if [ -e "$TARGET" ]; then
        mv "$TARGET" "$HOME/.Trash/MacPowerToys-$(date +%Y%m%d-%H%M%S).app" || exit 1
    fi
    ditto "$INSTALL_APP" "$TARGET" || exit 1
    codesign --verify --deep --strict "$TARGET" || exit 1
    open "$TARGET"
    echo "Installed $(defaults read "$TARGET/Contents/Info.plist" CFBundleShortVersionString) ($(defaults read "$TARGET/Contents/Info.plist" CFBundleVersion))"
fi

exit $FAILED
