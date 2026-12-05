#!/bin/sh
# Sets the version of the built product from git, so nothing is bumped by hand:
#
#   CFBundleShortVersionString  MAJOR.MINOR.PATCH
#       MAJOR.MINOR  the newest tag named vMAJOR.MINOR (e.g. v1.2) on HEAD;
#                    without one, MARKETING_VERSION from project.base.yml
#       PATCH        commits since that tag (without a tag: all commits)
#   CFBundleVersion  the number of commits on HEAD (always rises)
#
# Start a new minor or major version by tagging: git tag v1.3 && git push origin v1.3
# Runs as a post-build phase, before Xcode signs the product, for the app and
# the widget alike so their versions match.
# Without git (e.g. a source tarball) the plist keeps the values from the project.
#
# An edition kept in another repository (the Photonix edition) sets
# BUILD_NUMBER_EXTRA_ROOT to that repository. Its commits are added to the
# build number, and those made since the tag to PATCH, so a commit in either
# repository raises both.

set -eu

plist="${TARGET_BUILD_DIR}/${INFOPLIST_PATH}"
root="${POWERTOYS_ROOT:-${SRCROOT}}"

if ! build=$(git -C "${root}" rev-list --count HEAD 2>/dev/null); then
    echo "warning: git not available, keeping the project's version"
    exit 0
fi

tag=$(git -C "${root}" describe --tags --abbrev=0 --match 'v[0-9]*.[0-9]*' --exclude 'v*.*.*' 2>/dev/null || true)
if [ -n "${tag}" ]; then
    base="${tag#v}"
    patch=$(git -C "${root}" rev-list --count "${tag}..HEAD")
    tag_time=$(git -C "${root}" log -1 --format=%ct "${tag}")
else
    base="${MARKETING_VERSION}"
    patch="${build}"
    tag_time=""
fi

if ! echo "${base}" | grep -Eq '^[0-9]+\.[0-9]+$'; then
    echo "error: version base '${base}' must be MAJOR.MINOR (tag vMAJOR.MINOR or MARKETING_VERSION)"
    exit 1
fi

extra_root="${BUILD_NUMBER_EXTRA_ROOT:-}"
if [ -n "${extra_root}" ]; then
    if ! extra=$(git -C "${extra_root}" rev-list --count HEAD 2>/dev/null); then
        echo "error: BUILD_NUMBER_EXTRA_ROOT (${extra_root}) is not a git repository"
        exit 1
    fi
    build=$((build + extra))
    if [ -n "${tag_time}" ]; then
        extra_patch=$(git -C "${extra_root}" rev-list --count --since="${tag_time}" HEAD)
    else
        extra_patch="${extra}"
    fi
    patch=$((patch + extra_patch))
fi

version="${base}.${patch}"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${version}" "${plist}"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion ${build}" "${plist}"
echo "Version ${version} (${build})"
