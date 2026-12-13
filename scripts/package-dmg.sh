#!/usr/bin/env bash
set -euo pipefail

# MenuClear Release DMG Packaging Script (External-Disk Offload Enforced)
# NOTE: Developer ID signing, notarization, and release upload are strictly opt-in via env vars.
# Never publishes to production without explicit user authorization.

if [[ ! -d "/Volumes/SheetMileBuild" || ! -w "/Volumes/SheetMileBuild" ]]; then
  echo "ERROR: /Volumes/SheetMileBuild must be mounted and writable." >&2
  exit 1
fi

SRC_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DERIVED="/Volumes/SheetMileBuild/Developer/DerivedData/MenuClear"
DIST_DIR="/Volumes/SheetMileBuild/Staging/MenuClear-dist"
VERSION="${MENUCLEAR_VERSION:-1.0.0-beta.1}"

"$SRC_ROOT/scripts/build-macos.sh" test-core
"$SRC_ROOT/scripts/build-macos.sh" build-app Release

APP_SRC="$DERIVED/Build/Products/Release/MenuClear.app"
DMG_STAGE="$DIST_DIR/dmg-root"
DMG_OUT="$DIST_DIR/MenuClear-${VERSION}.dmg"

rm -rf "$DMG_STAGE" "$DMG_OUT"
mkdir -p "$DMG_STAGE"
cp -R "$APP_SRC" "$DMG_STAGE/"
ln -s /Applications "$DMG_STAGE/Applications"

if [[ -n "${DEVELOPER_ID_APPLICATION:-}" ]]; then
  echo "Signing MenuClear.app with Developer ID: $DEVELOPER_ID_APPLICATION"
  codesign --deep --force --options runtime --timestamp \
    --entitlements "$SRC_ROOT/App/MenuClearApp/Resources/MenuClear.entitlements" \
    --sign "$DEVELOPER_ID_APPLICATION" \
    "$DMG_STAGE/MenuClear.app"
fi

hdiutil create \
  -volname "MenuClear" \
  -srcfolder "$DMG_STAGE" \
  -ov -format UDZO \
  "$DMG_OUT"

if [[ -n "${NOTARYTOOL_PROFILE:-}" ]]; then
  echo "Submitting DMG for Apple notarization via profile: $NOTARYTOOL_PROFILE"
  xcrun notarytool submit "$DMG_OUT" --keychain-profile "$NOTARYTOOL_PROFILE" --wait
  xcrun stapler staple "$DMG_OUT"
fi

shasum -a 256 "$DMG_OUT"
echo "DMG_READY=$DMG_OUT"
