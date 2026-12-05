#!/bin/sh
# Sets CFBundleVersion of the built product to the number of commits on HEAD,
# so every build made from a new commit gets a higher build number.
# Runs as a post-build phase, before Xcode signs the product.
# Without git (e.g. a source tarball) the plist keeps CURRENT_PROJECT_VERSION.
#
# An edition kept in another repository (the Photonix edition) sets
# BUILD_NUMBER_EXTRA_ROOT to that repository: its commits are added, so a
# commit in either repository raises the build number.

set -eu

plist="${TARGET_BUILD_DIR}/${INFOPLIST_PATH}"

if ! count=$(git -C "${POWERTOYS_ROOT:-${SRCROOT}}" rev-list --count HEAD 2>/dev/null); then
    echo "warning: git not available, keeping CFBundleVersion ${CURRENT_PROJECT_VERSION}"
    exit 0
fi

extra_root="${BUILD_NUMBER_EXTRA_ROOT:-}"
if [ -n "${extra_root}" ]; then
    if ! extra=$(git -C "${extra_root}" rev-list --count HEAD 2>/dev/null); then
        echo "error: BUILD_NUMBER_EXTRA_ROOT (${extra_root}) is not a git repository"
        exit 1
    fi
    count=$((count + extra))
fi

/usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${count}" "${plist}"
echo "CFBundleVersion = ${count}"
