#!/bin/bash
# Builds every edition of Mac PowerToys checked out here: the native edition,
# and the Photonix edition when PhotonixEdition/ is present. Run it after
# pulling, so a change to the shared logic that breaks either edition shows
# up at once.
#
#   Scripts/build-all.sh [--pull] [--release]
#
#   --pull      git pull --ff-only in this repository (and PhotonixEdition/) first
#   --release   build the Release configuration (default: Debug)
set -uo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PHOTONIX_EDITION="$ROOT/PhotonixEdition"
CONFIGURATION=Debug
PULL=false

for arg in "$@"; do
    case "$arg" in
        --pull) PULL=true ;;
        --release) CONFIGURATION=Release ;;
        -h|--help) sed -n '2,10p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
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

# build <name> <directory> [extra xcodebuild arguments...]
build() {
    local name="$1" dir="$2"
    shift 2
    local log="$dir/build/build-all.log"
    mkdir -p "$dir/build"
    echo "==> Building $name ($CONFIGURATION)"
    if (cd "$dir" && xcodegen generate --quiet \
            && xcodebuild -project MacPowerToys.xcodeproj -scheme MacPowerToys \
                -configuration "$CONFIGURATION" -derivedDataPath build/DerivedData "$@" build) >"$log" 2>&1; then
        RESULTS+=("✅ $name: $dir/build/DerivedData/Build/Products/$CONFIGURATION/MacPowerToys.app")
    else
        FAILED=1
        RESULTS+=("❌ $name: failed, full log in $log")
        grep -E "error:" "$log" | sort -u | head -20
    fi
}

build "Native edition" "$ROOT"

if [ -d "$PHOTONIX_EDITION" ]; then
    # Its UI library comes from a licensed package registry; see its README
    # for the one-time registry login.
    # It is sandboxed with an App Group, so it needs provisioning profiles,
    # which Xcode makes and renews for the Team in Config/Signing.local.xcconfig.
    build "Photonix edition" "$PHOTONIX_EDITION" -allowProvisioningUpdates
else
    RESULTS+=("⏭️  Photonix edition: not checked out, skipped")
fi

echo
printf '%s\n' "${RESULTS[@]}"
exit $FAILED
