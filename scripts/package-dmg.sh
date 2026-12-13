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
STAMP="$(date +%Y%m%d-%H%M%S)"
DMG_STAGE="$DIST_DIR/dmg-root-${VERSION}-${STAMP}"
DMG_OUT="$DIST_DIR/MenuClear-${VERSION}.dmg"

mkdir -p "$DMG_STAGE"
ditto "$APP_SRC" "$DMG_STAGE/MenuClear.app"
ln -sfn /Applications "$DMG_STAGE/Applications"

SIGN_ID="${CODESIGN_IDENTITY:-${DEVELOPER_ID_APPLICATION:-}}"
if [[ -z "$SIGN_ID" ]]; then
  SIGN_ID="$(security find-identity -v -p codesigning 2>/dev/null | awk -F'"' '/Developer ID Application:/{print $2; exit}')"
fi
if [[ -z "$SIGN_ID" ]]; then
  SIGN_ID="$(security find-identity -v -p codesigning 2>/dev/null | awk -F'"' '/Apple Development:/{print $2; exit}')"
fi

if [[ -n "$SIGN_ID" ]]; then
  echo "Signing MenuClear.app with stable certificate: $SIGN_ID"
  TIMESTAMP_FLAG="--timestamp=none"
  if [[ "$SIGN_ID" == *"Developer ID"* ]]; then
    TIMESTAMP_FLAG="--timestamp"
  fi
  codesign --deep --force --options runtime "$TIMESTAMP_FLAG" \
    --entitlements "$SRC_ROOT/App/MenuClearApp/Resources/MenuClear.entitlements" \
    --sign "$SIGN_ID" \
    "$DMG_STAGE/MenuClear.app"

  codesign --verify --deep --strict --verbose=2 "$DMG_STAGE/MenuClear.app"
  DR_OUT="$(codesign -dr - "$DMG_STAGE/MenuClear.app" 2>&1)"
  echo "$DR_OUT"
  if [[ "$DR_OUT" != *"anchor apple generic"* ]]; then
    echo "ERROR: Designated requirement is not certificate-pinned (TCC would break on rebuilds)!" >&2
    exit 1
  fi
else
  echo "WARNING: No Apple Development or Developer ID certificate found; packaging ad-hoc build." >&2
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
echo "SIGNED_APP=$DMG_STAGE/MenuClear.app"
echo "DMG_READY=$DMG_OUT"
