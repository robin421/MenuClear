#!/usr/bin/env bash
set -euo pipefail

# MenuClear Clean Local Installer (Certificate-Signed + LaunchServices Hygiene + Optional TCC Reset)
# Zero `rm` commands; all build artifacts stay on external APFS volume /Volumes/SheetMileBuild.

SRC_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DERIVED="/Volumes/SheetMileBuild/Developer/DerivedData/MenuClear"
LSREG="/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister"
VERSION="${MENUCLEAR_VERSION:-1.0.0-beta.1}"
RESET_TCC=false
OPEN_SETTINGS=false

for arg in "$@"; do
  case "$arg" in
    --reset-tcc) RESET_TCC=true ;;
    --open-settings) OPEN_SETTINGS=true ;;
  esac
done

PKG_LOG="$("$SRC_ROOT/scripts/package-dmg.sh")"
echo "$PKG_LOG"

SIGNED_APP="$(printf '%s\n' "$PKG_LOG" | awk -F= '/^SIGNED_APP=/{print $2; exit}')"
DMG_OUT="$(printf '%s\n' "$PKG_LOG" | awk -F= '/^DMG_READY=/{print $2; exit}')"

if [[ -z "$SIGNED_APP" || ! -d "$SIGNED_APP" ]]; then
  echo "ERROR: SIGNED_APP not found." >&2
  exit 1
fi

# 1. Stop any running instance cleanly
osascript -e 'tell application id "com.menuclear.app" to quit' >/dev/null 2>&1 || true
sleep 0.5
pkill -x MenuClear >/dev/null 2>&1 || true
sleep 0.3

# 2. Unregister ad-hoc DerivedData builds so LaunchServices & System Settings ONLY see /Applications/MenuClear.app
for stale in \
  "$DERIVED/Build/Products/Debug/MenuClear.app" \
  "$DERIVED/Build/Products/Release/MenuClear.app"; do
  if [[ -d "$stale" ]]; then
    "$LSREG" -u "$stale" >/dev/null 2>&1 || true
  fi
done

# 3. Install certificate-signed bundle to /Applications/MenuClear.app and verify in-place
ditto "$SIGNED_APP" "/Applications/MenuClear.app"
codesign --verify --deep --strict --verbose=2 "/Applications/MenuClear.app"
DR_INSTALLED="$(codesign -dr - "/Applications/MenuClear.app" 2>&1)"
echo "INSTALLED_DR: $DR_INSTALLED"
if [[ "$DR_INSTALLED" != *"anchor apple generic"* ]]; then
  echo "ERROR: /Applications/MenuClear.app is not certificate-signed!" >&2
  exit 1
fi

# 4. Register /Applications/MenuClear.app as the authoritative LaunchServices bundle
"$LSREG" -f "/Applications/MenuClear.app"

# 5. Update repo dist/ DMG copy
mkdir -p "$SRC_ROOT/dist"
ditto "$DMG_OUT" "$SRC_ROOT/dist/MenuClear-${VERSION}.dmg"

# 6. Optionally clear stale pre-signing CDHash TCC entry using Apple's official tccutil
if [[ "$RESET_TCC" == true ]]; then
  echo "Resetting stale Accessibility TCC record for com.menuclear.app via /usr/bin/tccutil..."
  /usr/bin/tccutil reset Accessibility com.menuclear.app
fi

# 7. Launch cleanly
if [[ "$OPEN_SETTINGS" == true ]]; then
  open -n /Applications/MenuClear.app --args --open-settings
else
  open /Applications/MenuClear.app
fi

echo "INSTALLED=/Applications/MenuClear.app"
