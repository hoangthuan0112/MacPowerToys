#!/bin/bash
# Releases the build distributed outside the App Store: the Photonix edition
# without the sandbox (PhotonixEdition/project.direct.yml), on GitHub Releases.
#
#   Scripts/release.sh             build, sign, notarize, pack: build/release.noindex/<version>/
#   Scripts/release.sh --publish   the same, then publish the GitHub release
#   Scripts/release.sh --beta      the same, published as a beta (a GitHub prerelease)
#   Scripts/release.sh --promote 1.0.160   turn that beta into the release, unchanged
#
# Options:
#   --publish            create the GitHub release v<version> with the DMG and appcast.xml
#   --beta               publish as a prerelease instead: only Macs with "Receive Beta
#                        Updates" on get it; users and the download link keep the release
#   --promote VERSION    make the beta VERSION the latest release (nothing is rebuilt, so
#                        users get exactly the build that was tested)
#   --notes-file FILE    release notes (Markdown) instead of GitHub's generated ones;
#                        the update window then shows them, not the GitHub page
#   --allow-dirty        build with uncommitted changes (never with --publish)
#
# Steps:
#   1. archive the Release build (version and build number from git, Scripts/set-version.sh)
#   2. export it signed with Developer ID and have Apple notarize it: with the
#      Developer ID certificate in the keychain and the App Store Connect API key
#      stored by `notarytool store-credentials $NOTARY_PROFILE` (default
#      MacPowerToys-Notary) when both are there, otherwise through the Apple
#      account signed in to Xcode (no password is stored here)
#   3. staple the notarization ticket and check the app with Gatekeeper
#   4. pack MacPowerToys-<version>.dmg (app + Applications shortcut)
#   5. sign the DMG with Sparkle's EdDSA key and write appcast.xml, the update feed
#      the app reads from the latest release (SUFeedURL in project.direct.yml)
#   6. with --publish: tag v<version> on the pushed commit and create the release,
#      with the DMG also as MacPowerToys.dmg (a download link that never changes)
#   7. with --publish or --beta: put its appcast.xml on the "beta" prerelease too,
#      the feed of Macs on the beta channel (MPTBetaFeedURL in project.direct.yml)
#
# One-time setup and the details: "Releasing" in PhotonixEdition/README.md.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PHOTONIX="$ROOT/PhotonixEdition"
REPO="hoangthuan0112/MacPowerToys"
PUBLISH=false
BETA=false
PROMOTE=""
ALLOW_DIRTY=false
NOTES_FILE=""

while [ $# -gt 0 ]; do
    case "$1" in
        --publish) PUBLISH=true ;;
        --beta) PUBLISH=true; BETA=true ;;
        --promote) shift; PROMOTE="${1:-}"; [ -n "$PROMOTE" ] || { echo "--promote needs a version" >&2; exit 2; } ;;
        --allow-dirty) ALLOW_DIRTY=true ;;
        --notes-file) shift; NOTES_FILE="$(cd "$(dirname "$1")" && pwd)/$(basename "$1")" ;;
        -h|--help) sed -n '2,36p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $1" >&2; exit 2 ;;
    esac
    shift
done

step() { printf '\n==> %s\n' "$*"; }
fail() { printf 'error: %s\n' "$*" >&2; exit 1; }

# Release notes (Markdown) as HTML for Sparkle's update window: headings, bullet
# lists, paragraphs, **bold**, `code` and [links](url), which is all the notes use.
# The style follows the window's light or dark appearance and system font.
notes_html() {
    python3 -I - "$1" <<'PY'
import html, re, sys

def inline(text):
    text = html.escape(text, quote=False)
    text = re.sub(r"`([^`]+)`", r"<code>\1</code>", text)
    text = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", text)
    return re.sub(r"\[([^\]]+)\]\((https?://[^)\s]+)\)", r'<a href="\2">\1</a>', text)

out = ["<style>:root{color-scheme:light dark}"
       "body{font:13px -apple-system,sans-serif;margin:8px 12px}"
       "h1,h2,h3{font-size:14px;margin:12px 0 4px}style+h1,style+h2,style+h3{margin-top:0}"
       "ul{margin:4px 0;padding-left:20px}li{margin:2px 0}p{margin:6px 0}"
       "code{font:12px ui-monospace,monospace}</style>"]
in_list = False
for line in open(sys.argv[1], encoding="utf-8").read().splitlines():
    line = line.rstrip()
    item = re.match(r"\s*[-*]\s+(.*)", line)
    if item:
        if not in_list:
            out.append("<ul>")
            in_list = True
        out.append(f"<li>{inline(item.group(1))}</li>")
        continue
    if in_list:
        out.append("</ul>")
        in_list = False
    heading = re.match(r"(#{1,3})\s+(.*)", line)
    if heading:
        out.append(f"<h{len(heading.group(1))}>{inline(heading.group(2))}</h{len(heading.group(1))}>")
    elif line:
        out.append(f"<p>{inline(line)}</p>")
if in_list:
    out.append("</ul>")
# Inside a CDATA section, so its end marker must not appear.
print("\n".join(out).replace("]]>", "]]&gt;"))
PY
}

# The beta channel's feed: the appcast.xml of the "beta" prerelease. Every
# publish, beta or release, puts its appcast there, so testers always get the
# newest build.
update_beta_feed() {
    if ! gh release view beta --repo "$REPO" >/dev/null 2>&1; then
        gh release create beta --repo "$REPO" --prerelease --target main \
            --title "Beta update feed" \
            --notes "The update feed of Macs with Receive Beta Updates on (Settings > General). Not a version: download a release instead."
    fi
    gh release upload beta "$1" --repo "$REPO" --clobber
}

# MARK: Promote a beta

if [ -n "$PROMOTE" ]; then
    V="${PROMOTE#v}"
    command -v gh >/dev/null || fail "The GitHub CLI is not installed (brew install gh)."
    pre=$(gh release view "v$V" --repo "$REPO" --json isPrerelease -q .isPrerelease 2>/dev/null) \
        || fail "There is no v$V on GitHub."
    [ "$pre" = true ] || fail "v$V is already a release."
    step "Promoting the beta v$V to the latest release"
    LATEST_DIR="$ROOT/build/release.noindex/$V/latest"
    mkdir -p "$LATEST_DIR"
    if [ -f "$ROOT/build/release.noindex/$V/MacPowerToys-$V.dmg" ]; then
        ln -f "$ROOT/build/release.noindex/$V/MacPowerToys-$V.dmg" "$LATEST_DIR/MacPowerToys.dmg"
    else
        gh release download "v$V" --repo "$REPO" --pattern "MacPowerToys-$V.dmg" --dir "$LATEST_DIR" --clobber
        mv "$LATEST_DIR/MacPowerToys-$V.dmg" "$LATEST_DIR/MacPowerToys.dmg"
    fi
    gh release upload "v$V" "$LATEST_DIR/MacPowerToys.dmg" --repo "$REPO" --clobber
    gh release edit "v$V" --repo "$REPO" --prerelease=false --latest --title "Mac PowerToys $V"
    echo "Released: https://github.com/$REPO/releases/tag/v$V"
    echo "Users get it at their next check; the download link now gives $V."
    exit 0
fi

# MARK: Checks

[ -d "$PHOTONIX" ] || fail "PhotonixEdition/ is not checked out (see its README)."
command -v xcodegen >/dev/null || fail "xcodegen is not installed (brew install xcodegen)."
$PUBLISH && $ALLOW_DIRTY && fail "--publish and --allow-dirty cannot go together."
[ -z "$NOTES_FILE" ] || [ -f "$NOTES_FILE" ] || fail "No such notes file: $NOTES_FILE"

for repo in "$ROOT" "$PHOTONIX"; do
    if [ -n "$(git -C "$repo" status --porcelain)" ] && ! $ALLOW_DIRTY; then
        fail "$repo has uncommitted changes. Commit them (the version comes from the commits), or pass --allow-dirty for a test build."
    fi
    if $PUBLISH; then
        git -C "$repo" fetch --quiet origin
        upstream=$(git -C "$repo" rev-parse --abbrev-ref --symbolic-full-name '@{u}' 2>/dev/null) \
            || fail "$repo: the branch has no upstream."
        [ "$(git -C "$repo" rev-list --count "$upstream..HEAD")" = 0 ] \
            || fail "$repo has commits that are not pushed. Push first, so the release matches GitHub."
    fi
done

if $PUBLISH; then
    command -v gh >/dev/null || fail "The GitHub CLI is not installed (brew install gh)."
    gh auth status >/dev/null 2>&1 || fail "Not signed in to GitHub: gh auth login"
fi

TEAM_ID=$(sed -n 's/^ *DEVELOPMENT_TEAM *= *\([A-Z0-9]*\).*/\1/p' "$ROOT/Config/Signing.local.xcconfig" 2>/dev/null | tail -1)
[ -n "$TEAM_ID" ] || fail "No Team ID: put DEVELOPMENT_TEAM in Config/Signing.local.xcconfig (see Config/Signing.xcconfig)."

# MARK: 1. Archive

OUT="$ROOT/build/release.noindex"
WORK="$OUT/in-progress"
rm -rf "$WORK"
mkdir -p "$WORK"
ARCHIVE="$WORK/MacPowerToys.xcarchive"
LOG="$WORK/xcodebuild.log"

step "Archiving (Release)"
(cd "$PHOTONIX" && xcodegen generate --quiet --spec project.direct.yml)
if ! (cd "$PHOTONIX" && xcodebuild -project MacPowerToysDirect.xcodeproj -scheme MacPowerToys \
        -configuration Release -derivedDataPath build/DerivedData-Direct.noindex \
        -archivePath "$ARCHIVE" archive) >"$LOG" 2>&1; then
    grep -E "error:" "$LOG" | sort -u | head -20
    fail "archive failed, full log in $LOG"
fi

PLIST="$ARCHIVE/Products/Applications/MacPowerToys.app/Contents/Info.plist"
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$PLIST")
BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$PLIST")
MIN_OS=$(/usr/libexec/PlistBuddy -c "Print :LSMinimumSystemVersion" "$PLIST")
ED_KEY=$(/usr/libexec/PlistBuddy -c "Print :SUPublicEDKey" "$PLIST" 2>/dev/null || true)
echo "Mac PowerToys $VERSION ($BUILD), macOS $MIN_OS or later"

SPARKLE_BIN=$(find "$PHOTONIX/build/DerivedData-Direct.noindex/SourcePackages/artifacts" -type d -path '*/Sparkle/bin' 2>/dev/null | head -1)
[ -n "$SPARKLE_BIN" ] || fail "Sparkle's tools were not found next to the build."
if [ -z "$ED_KEY" ]; then
    fail "No Sparkle key yet, so the released app could not check its updates. Once per developer:
    \"$SPARKLE_BIN/generate_keys\"
  creates the key in your login keychain and prints the public key. Put it in
  SPARKLE_PUBLIC_KEY in PhotonixEdition/project.direct.yml, commit, and run this again.
  Keep a copy of the private key somewhere safe: \"$SPARKLE_BIN/generate_keys\" -x <file>"
fi

DEST="$OUT/$VERSION"
DMG_NAME="MacPowerToys-$VERSION.dmg"
REUSE=false
if [ -e "$DEST" ]; then
    # Built before without --publish: publish exactly what was checked then.
    if $PUBLISH && [ -f "$DEST/$DMG_NAME" ] && [ -f "$DEST/appcast.xml" ]; then
        REUSE=true
        echo "Using the DMG and appcast already built in $DEST"
        rm -rf "$WORK"
    else
        fail "$DEST already exists. A new release needs a new commit (a new version); delete that folder to rebuild this one."
    fi
fi

if ! $REUSE; then

# MARK: 2. Developer ID export and notarization

DEV_ID=$(security find-identity -v -p codesigning | sed -n "s/.*\"\(Developer ID Application: .*($TEAM_ID)\)\"/\1/p" | head -1)
NOTARY_PROFILE="${NOTARY_PROFILE:-MacPowerToys-Notary}"
LOCAL_SIGNING=false
if [ -n "$DEV_ID" ] && xcrun notarytool history --keychain-profile "$NOTARY_PROFILE" >/dev/null 2>&1; then
    LOCAL_SIGNING=true
fi

if $LOCAL_SIGNING; then

# The Developer ID certificate in the keychain signs, and notarytool sends the
# app with the App Store Connect API key stored as $NOTARY_PROFILE, so no
# Apple account has to be signed in to Xcode.
step "Signing with $DEV_ID"
cat >"$WORK/ExportOptions.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key><string>developer-id</string>
    <key>destination</key><string>export</string>
    <key>signingStyle</key><string>manual</string>
    <key>signingCertificate</key><string>Developer ID Application</string>
    <key>teamID</key><string>$TEAM_ID</string>
</dict>
</plist>
EOF
APP_DIR="$WORK/notarized"
if ! xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportOptionsPlist "$WORK/ExportOptions.plist" \
        -exportPath "$APP_DIR" >>"$LOG" 2>&1; then
    grep -E "error:|Error" "$LOG" | sort -u | tail -15
    fail "Developer ID export failed, full log in $LOG."
fi
APP="$APP_DIR/MacPowerToys.app"
[ -d "$APP" ] || fail "The export has no MacPowerToys.app (see $LOG)."

step "Notarizing with the API key \"$NOTARY_PROFILE\" (usually a few minutes)"
ditto -c -k --keepParent "$APP" "$WORK/MacPowerToys.zip"
if ! xcrun notarytool submit "$WORK/MacPowerToys.zip" --keychain-profile "$NOTARY_PROFILE" \
        --wait --timeout 30m 2>&1 | tee -a "$LOG" | tee "$WORK/notary.txt" | grep -E "id:|status:"; then
    true
fi
if ! grep -q "status: Accepted" "$WORK/notary.txt"; then
    id=$(sed -n 's/^ *id: //p' "$WORK/notary.txt" | head -1)
    fail "Apple did not accept the app. Its reasons:
  xcrun notarytool log ${id:-<id>} --keychain-profile $NOTARY_PROFILE"
fi
rm -f "$WORK/MacPowerToys.zip"

else

# Without them, Xcode signs with a cloud-managed certificate and notarizes
# through the Apple account signed in to it (Settings > Accounts).
step "Signing with Developer ID and uploading to Apple's notary service"
cat >"$WORK/ExportOptions.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>method</key><string>developer-id</string>
    <key>destination</key><string>upload</string>
    <key>signingStyle</key><string>automatic</string>
    <key>teamID</key><string>$TEAM_ID</string>
</dict>
</plist>
EOF
if ! xcodebuild -exportArchive -archivePath "$ARCHIVE" -exportOptionsPlist "$WORK/ExportOptions.plist" \
        -exportPath "$WORK/upload" -allowProvisioningUpdates >>"$LOG" 2>&1; then
    grep -E "error:|Error" "$LOG" | sort -u | tail -15
    fail "Developer ID export or notarization upload failed, full log in $LOG.
  The Apple account in Xcode (Settings > Accounts) must be the team's Account Holder or Admin
  for Xcode to make the Developer ID certificate."
fi

# MARK: 3. Notarized app

step "Waiting for notarization (usually a few minutes)"
APP_DIR="$WORK/notarized"
for attempt in $(seq 1 60); do
    if xcodebuild -exportNotarizedApp -archivePath "$ARCHIVE" -exportPath "$APP_DIR" >>"$LOG" 2>&1; then
        break
    fi
    [ "$attempt" -lt 60 ] || fail "Not notarized after 30 minutes. Apple's answer is in $LOG; run
  xcodebuild -exportNotarizedApp -archivePath \"$ARCHIVE\" -exportPath \"$APP_DIR\"
  later, or check the history in Xcode's Organizer."
    sleep 30
done
APP="$APP_DIR/MacPowerToys.app"
[ -d "$APP" ] || fail "The notarized export has no MacPowerToys.app (see $LOG)."

fi

xcrun stapler staple "$APP" >>"$LOG" 2>&1 || true
xcrun stapler validate "$APP" || fail "The app has no notarization ticket stapled."
spctl --assess --type execute --verbose=2 "$APP" 2>&1 | tee -a "$LOG" | grep -q "Notarized Developer ID" \
    || fail "Gatekeeper does not accept the app (see $LOG)."
echo "Notarized, stapled and accepted by Gatekeeper"

# MARK: 4. DMG

step "Packing the DMG"
STAGE="$WORK/dmg"
mkdir -p "$STAGE"
ditto "$APP" "$STAGE/MacPowerToys.app"
ln -s /Applications "$STAGE/Applications"
hdiutil create -quiet -volname "Mac PowerToys" -srcfolder "$STAGE" -ov -format UDZO "$WORK/$DMG_NAME"
# The app inside is what Gatekeeper checks; a local Developer ID certificate, if
# there is one, also signs the DMG itself.
if [ -n "$DEV_ID" ]; then
    codesign --sign "$DEV_ID" --timestamp "$WORK/$DMG_NAME"
fi

# MARK: 5. Sparkle signature and appcast

step "Writing the update feed"
SIGNATURE=$("$SPARKLE_BIN/sign_update" "$WORK/$DMG_NAME")
case "$SIGNATURE" in
    *sparkle:edSignature=*) ;;
    *) fail "sign_update did not sign the DMG: $SIGNATURE" ;;
esac
# What Sparkle's update window shows. With --notes-file, the notes themselves, as
# HTML in <description>: a releaseNotesLink would show the whole GitHub page,
# header and all. The full history stays a button away (fullReleaseNotesLink).
# Without notes, GitHub writes them, so the window shows the release page.
if [ -n "$NOTES_FILE" ]; then
    NOTES_HTML=$(notes_html "$NOTES_FILE") || fail "Could not turn $NOTES_FILE into HTML."
    RELEASE_NOTES="<description><![CDATA[$NOTES_HTML]]></description>
      <sparkle:fullReleaseNotesLink>https://github.com/$REPO/releases</sparkle:fullReleaseNotesLink>"
else
    RELEASE_NOTES="<sparkle:releaseNotesLink>https://github.com/$REPO/releases/tag/v$VERSION</sparkle:releaseNotesLink>"
fi
cat >"$WORK/appcast.xml" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0" xmlns:sparkle="http://www.andymatuschak.org/xml-namespaces/sparkle">
  <channel>
    <title>Mac PowerToys</title>
    <item>
      <title>Mac PowerToys $VERSION</title>
      <pubDate>$(LC_ALL=C date -R)</pubDate>
      <sparkle:version>$BUILD</sparkle:version>
      <sparkle:shortVersionString>$VERSION</sparkle:shortVersionString>
      <sparkle:minimumSystemVersion>$MIN_OS</sparkle:minimumSystemVersion>
      $RELEASE_NOTES
      <enclosure url="https://github.com/$REPO/releases/download/v$VERSION/$DMG_NAME" type="application/octet-stream" $SIGNATURE />
    </item>
  </channel>
</rss>
EOF

mkdir -p "$DEST"
mv "$WORK/$DMG_NAME" "$WORK/appcast.xml" "$DEST/"
mv "$ARCHIVE" "$DEST/"
mv "$LOG" "$DEST/"
rm -rf "$WORK"
echo "Ready in $DEST"

fi

# MARK: 6. GitHub release

if ! $PUBLISH; then
    printf '\nNot published. To publish this version, run: Scripts/release.sh --publish\n'
    printf '(it publishes the files above, as long as no commit was added since)\n'
    exit 0
fi

notes=(--generate-notes)
[ -z "$NOTES_FILE" ] || notes=(--notes-file "$NOTES_FILE")

if $BETA; then
    step "Publishing v$VERSION as a beta on GitHub"
    gh release create "v$VERSION" "$DEST/$DMG_NAME" "$DEST/appcast.xml" \
        --repo "$REPO" --target "$(git -C "$ROOT" rev-parse HEAD)" --prerelease \
        --title "Mac PowerToys $VERSION (beta)" "${notes[@]}"
    update_beta_feed "$DEST/appcast.xml"
    echo "Published as a beta: https://github.com/$REPO/releases/tag/v$VERSION"
    echo "Macs with Receive Beta Updates on get it. When it is good: Scripts/release.sh --promote $VERSION"
    exit 0
fi

step "Publishing v$VERSION on GitHub"
# The same DMG also goes up as MacPowerToys.dmg, so one link always downloads
# the latest version (the README's download button):
#   https://github.com/$REPO/releases/latest/download/MacPowerToys.dmg
LATEST_DMG="$DEST/latest/MacPowerToys.dmg"
mkdir -p "$DEST/latest"
ln -f "$DEST/$DMG_NAME" "$LATEST_DMG"
gh release create "v$VERSION" "$DEST/$DMG_NAME" "$LATEST_DMG" "$DEST/appcast.xml" \
    --repo "$REPO" --target "$(git -C "$ROOT" rev-parse HEAD)" \
    --title "Mac PowerToys $VERSION" "${notes[@]}"
echo "Published: https://github.com/$REPO/releases/tag/v$VERSION"
update_beta_feed "$DEST/appcast.xml"
echo "Download link: https://github.com/$REPO/releases/latest/download/MacPowerToys.dmg"
