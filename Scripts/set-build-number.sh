#!/bin/sh
# Sets CFBundleVersion of the built product to the number of commits on HEAD,
# so every build made from a new commit gets a higher build number.
# Runs as a post-build phase, before Xcode signs the product.
# Without git (e.g. a source tarball) the plist keeps CURRENT_PROJECT_VERSION.

set -eu

plist="${TARGET_BUILD_DIR}/${INFOPLIST_PATH}"

if ! count=$(git -C "${POWERTOYS_ROOT:-${SRCROOT}}" rev-list --count HEAD 2>/dev/null); then
    echo "warning: git not available, keeping CFBundleVersion ${CURRENT_PROJECT_VERSION}"
    exit 0
fi

/usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${count}" "${plist}"
echo "CFBundleVersion = ${count}"
