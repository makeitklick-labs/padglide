#!/bin/bash
# Builds the download: Padglide-<version>.dmg, signed with a Developer ID and notarized by Apple.
#
#   scripts/release.sh            the real thing; needs the certificate and the notary profile, see docs/release.md
#   scripts/release.sh --local    the same steps without Apple: signed ad hoc, not notarized. For trying the script
#                                 only. Gatekeeper refuses such a download on every other Mac.
#
# Environment:
#   PADGLIDE_SIGN_IDENTITY    the certificate to sign with. Default: the first "Developer ID Application" in the keychain.
#   PADGLIDE_NOTARY_PROFILE   the name given to `xcrun notarytool store-credentials`. Default: padglide-notary.
set -euo pipefail

cd "$(dirname "$0")/.."
LOCAL=no
[ "${1:-}" = "--local" ] && LOCAL=yes
PROFILE="${PADGLIDE_NOTARY_PROFILE:-padglide-notary}"
BUILD=.build/release
DIST="$BUILD/dist"

step() { printf '\n== %s\n' "$1"; }
fail() { printf 'release.sh: %s\n' "$1" >&2; exit 1; }

if [ "$LOCAL" = yes ]; then
    IDENTITY="-"
else
    IDENTITY="${PADGLIDE_SIGN_IDENTITY:-$(security find-identity -v -p codesigning | sed -n 's/.*"\(Developer ID Application: [^"]*\)".*/\1/p' | head -1)}"
    [ -n "$IDENTITY" ] || fail 'no "Developer ID Application" certificate in the keychain. docs/release.md says where it comes from.'
    # Fails here, before the build, if the profile is missing or its password was revoked.
    xcrun notarytool history --keychain-profile "$PROFILE" >/dev/null 2>&1 \
        || fail "the notary profile \"$PROFILE\" does not work. docs/release.md says how to store it."
fi

step "Build (Release, for Apple silicon and Intel)"
rm -rf "$BUILD"
mkdir -p "$BUILD"
# Signed below by hand, so that the script and not the project decides how.
xcodebuild -project Padglide.xcodeproj -scheme Padglide -configuration Release -derivedDataPath "$BUILD" \
    -destination "generic/platform=macOS" ONLY_ACTIVE_ARCH=NO ARCHS="arm64 x86_64" CODE_SIGNING_ALLOWED=NO build \
    2>"$BUILD/xcodebuild-errors.log" | grep -E "^/.*(error|warning):|BUILD (SUCCEEDED|FAILED)" || true
APP="$BUILD/Build/Products/Release/Padglide.app"
[ -d "$APP" ] || fail "the build left no app at $APP. See $BUILD/xcodebuild-errors.log"
VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")
DMG="$DIST/Padglide-$VERSION.dmg"
mkdir -p "$DIST"

step "Sign the app ($IDENTITY)"
# The app holds no other code. If that changes, this has to sign the inner parts first.
[ ! -d "$APP/Contents/Frameworks" ] || fail "the app has a Frameworks folder now; sign its contents before the app"
SIGN=(codesign --force --options runtime --sign "$IDENTITY")
[ "$LOCAL" = yes ] || SIGN+=(--timestamp)
"${SIGN[@]}" --entitlements App/Resources/Padglide.entitlements "$APP"
codesign --verify --strict "$APP"

notarize() {  # notarize FILE: sends it to Apple and waits for the verdict
    xcrun notarytool submit "$1" --keychain-profile "$PROFILE" --wait | tee "$DIST/notary.log"
    grep -q "status: Accepted" "$DIST/notary.log" || fail "Apple did not accept $1. See: xcrun notarytool log <id> --keychain-profile $PROFILE"
}

if [ "$LOCAL" = no ]; then
    step "Notarize the app"
    # The ticket is stapled to the app itself, so that it also starts offline once it is copied out of the disk image.
    ditto -c -k --keepParent "$APP" "$DIST/Padglide.zip"
    notarize "$DIST/Padglide.zip"
    rm "$DIST/Padglide.zip"
    xcrun stapler staple "$APP"
fi

step "Disk image"
STAGE="$BUILD/stage"
rm -rf "$STAGE" "$DMG"
mkdir -p "$STAGE"
ditto "$APP" "$STAGE/Padglide.app"
ln -s /Applications "$STAGE/Applications"
# The file system is left to hdiutil (APFS). Asking for HFS+ gave an image that macOS 27.2 called corrupt.
hdiutil create -volname "Padglide $VERSION" -srcfolder "$STAGE" -format UDZO -ov "$DMG" \
    >/dev/null 2>"$DIST/hdiutil.log" || { cat "$DIST/hdiutil.log" >&2; fail "could not make the disk image"; }
rm -f "$DIST/hdiutil.log"
SIGN_IMAGE=(codesign --force --sign "$IDENTITY")
[ "$LOCAL" = yes ] || SIGN_IMAGE+=(--timestamp)
"${SIGN_IMAGE[@]}" "$DMG"
hdiutil verify "$DMG" >/dev/null 2>&1 || fail "the disk image does not pass hdiutil verify"

if [ "$LOCAL" = no ]; then
    step "Notarize the disk image"
    notarize "$DMG"
    xcrun stapler staple "$DMG"

    step "Ask Gatekeeper"
    spctl --assess --type execute -vv "$APP"
    spctl --assess --type open --context context:primary-signature -vv "$DMG"
fi

step "Done"
lipo -archs "$APP/Contents/MacOS/Padglide"
shasum -a 256 "$DMG"
[ "$LOCAL" = no ] || echo "Built with --local: signed ad hoc and not notarized. Do not hand this file out."
