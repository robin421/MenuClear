#!/usr/bin/env bash
set -euo pipefail

# Strict External-Disk Build Harness (protects internal macOS SSD from build caches)
if [[ ! -d "/Volumes/SheetMileBuild" || ! -w "/Volumes/SheetMileBuild" ]]; then
  echo "ERROR: /Volumes/SheetMileBuild is not mounted or writable. Mount SheetMileBuild.sparseimage first." >&2
  exit 1
fi

SRC_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
STAGING="/Volumes/SheetMileBuild/Staging/MenuClear-macos"
DERIVED="/Volumes/SheetMileBuild/Developer/DerivedData/MenuClear"
SPM_PACKAGES="/Volumes/SheetMileBuild/Caches/swiftpm/SourcePackages"

mkdir -p "$STAGING" "$DERIVED" "$SPM_PACKAGES"

sync_to_apfs() {
  rsync -a --delete \
    --exclude='.git' \
    --exclude='.superpowers' \
    --exclude='._*' \
    --exclude='.DS_Store' \
    --exclude='*.xcodeproj' \
    --exclude='.build' \
    "$SRC_ROOT/" "$STAGING/"
}

ACTION="${1:-test-core}"
CONFIG="${2:-Debug}"

sync_to_apfs

case "$ACTION" in
  test-core)
    offload-run swift test --package-path "$STAGING/Packages/MenuClearCore"
    ;;
  build-spike)
    (
      cd "$STAGING"
      offload-run xcodegen generate --spec "$STAGING/project.yml"
      offload-run xcodebuild \
        -project "$STAGING/MenuClear.xcodeproj" \
        -scheme MenuClearSpike \
        -configuration "$CONFIG" \
        -derivedDataPath "$DERIVED" \
        -clonedSourcePackagesDirPath "$SPM_PACKAGES" \
        CODE_SIGN_IDENTITY="-" \
        CODE_SIGNING_REQUIRED=NO \
        build
    )
    echo "SPIKE_APP=$DERIVED/Build/Products/$CONFIG/MenuClearSpike.app"
    ;;
  build-app)
    (
      cd "$STAGING"
      offload-run xcodegen generate --spec "$STAGING/project.yml"
      offload-run xcodebuild \
        -project "$STAGING/MenuClear.xcodeproj" \
        -scheme MenuClearApp \
        -configuration "$CONFIG" \
        -derivedDataPath "$DERIVED" \
        -clonedSourcePackagesDirPath "$SPM_PACKAGES" \
        CODE_SIGN_IDENTITY="-" \
        CODE_SIGNING_REQUIRED=NO \
        build
    )
    echo "APP_PATH=$DERIVED/Build/Products/$CONFIG/MenuClear.app"
    ;;
  *)
    echo "Usage: $0 [test-core|build-spike|build-app] [Debug|Release]" >&2
    exit 2
    ;;
esac
