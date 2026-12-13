# Day-1 macOS 26.6.2 (Tahoe) Verification Spike Report

- **Date**: 2026-12-13
- **Machine**: macOS 26.6.2 (Build 25G83), Xcode 27.2, Apple Swift 6.4.2, MacBook Pro 14" Notch Display (`1512×982`, `safeAreaInsets.top = 32.0`, `auxL = 0...663`, `auxR = 848...1512`, Notch = `663...848`)
- **Executable**: `MenuClearSpike.app` (built via `offload-run` on `/Volumes/SheetMileBuild/Staging/MenuClear-macos`)

## Empirical Results (S1–S4)

### S1: `NSStatusItem` Spacer Push & Reflow — **PASS (with Critical macOS 26 Finding!)**
- **Critical Discovery 1 (`10_000` Cliff)**: Setting `NSStatusItem.length = 10_000` triggers macOS 26's ~5008pt clamp (`y: -33.0`) and **breaks WindowServer reflow**, leaving items stranded off-screen (`x = -4557` / `-14573`) when shrunk!
- **Critical Discovery 2 (`isVisible = false` Reflow Skip)**: Setting `isVisible = false` right after modifying `.length` causes macOS 26 to skip committing the shrunk width to WindowServer.
- **Verified Working Formula (`T1`)**: Keep all spacer items `isVisible = true` and use `pushLength = min(maxDisplayWidth + 400, 3_600)` (e.g., `1512`–`1912pt`) when collapsed, shrinking to `1` (invisible collapsed gap) or `18` (reorder divider):
  - `Initial (len=18)`: `anchor.x = 475.0`, `spacer.x = 449.0`, `probe.x = 423.0`
  - `Expanded (len=1512)`: `anchor.x = 475.0`, `spacer.x = -1045.0 (w:1520)`, `probe.x = -1071.0`
  - `Shrunk back to 18`: `anchor.x = 475.0`, `spacer.x = 449.0`, `probe.x = 423.0` (**Exact sub-pixel restoration!**)

### S2 & S3: `AXExtrasMenuBar` Discovery & `AXPress` Capability — **PASS**
- Without touching Screen Recording, `AXExtrasMenuBar` scan discovered **100% of active third-party and system menu bar items** on this Mac (`Flow`, `Swish`, `CodexUsageBar`, `BeszelBar`, `PopClip`, `Bob`, `欧路词典`, `Pest`, `Telegram`, `GeminiAppLauncher`, `AdGuard`, `Quantumult X Launch Helper` including live throughput string `23 KB/s`, `微信`, `Muse`, `Eagle`, `magpie`, `Google Drive`, `PasswordsMenuBarExtra`, `TextInputMenuAgent`, `聚焦`, plus `控制中心` items `com.apple.menuextra.battery`, `clock`, `wifi`, `controlcenter`).
- **100% of discovered real items (`48/48`) expose `AXPress`**.
- **Critical Discovery 3 (Control Center Ghost Elements)**: `控制中心` (Control Center) exposes ~22–25 empty ghost children with `size = (0×0)` at `(0, 982)`. `AccessibilityCatalogEngine` MUST filter out elements with `size.width <= 1 || size.height <= 1` and self-owned PID items.
- **Coordinate System Note**: `AXPosition` uses top-left screen origin (`y = 4...5`), whereas `NSWindow.frame` / `NSScreen.frame` use bottom-left Cocoa origin (`y = 949...950`).

### S4: Zero Screen Recording Default — **PASS**
- Cold start and full S1–S3 execution triggered **zero** `ScreenCaptureKit` initialization and **zero** Screen Recording permission prompts (`CGPreflightScreenCaptureAccess()` is non-prompting).

## Rulings Applied to Subsequent Tasks
1. **Spacer Push Width**: Replace hardcoded `10_000` with dynamic `SpacerLayout.recommendedPushWidth(maxDisplayWidth:)` = `min(max(maxDisplayWidth + 400, 1_800), 3_600)`, and represent collapsed inactive spacers (e.g. `privacySpacer` in normal mode) with `length = 1` + `isVisible = true` (never toggling `isVisible = false` to shrink).
2. **Zero External Network SPM Dependencies**: GitHub TLS access failed in build environment and Xcode's SPM resolver bypassed `SWIFTPM_CACHE_PATH` into `~/Library/Caches/org.swift.swiftpm`. Replaced `KeyboardShortcuts` with pure native Apple `Carbon.HIToolbox` (`RegisterEventHotKey`) and abstracted `Sparkle` behind `UpdateChecking` (`AppcastUpdateChecker`), delivering 100% offline, sub-10s builds with zero internal-disk cache leaks.
