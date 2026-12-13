# MenuClear v1.0 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans (recommended for 1× quota efficiency) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build MenuClear v1.0, a non-sandboxed native macOS menu bar manager (`macOS 15+`, native Liquid Glass on `macOS 26 Tahoe`) delivering zero-Screen-Recording default operation, three-zone folding, Notch-aware Floating Liquid Glass Bar, CJK+English Command Palette (`⌘⇧M`), one-click Privacy Clear (`⌘⇧P`), menu bar spacing control, and optional ScreenCaptureKit live pixel icons across `en / zh-Hans / ja / ko`.

**Architecture:** Split into a pure-Swift, unit-testable `MenuClearCore` Swift Package (state machine, notch/multi-monitor geometry, 4-language CJK fuzzy search, SF Symbol system mapper, config store, `LicenseProviding` gate) and a thin native `MenuClearApp` target generated via `XcodeGen` (`project.yml`) containing AppKit/SwiftUI engines (`StatusBarSpacerEngine`, `AccessibilityCatalogEngine`, `ClickProxyOrchestrator`, `OptionalLiveIconCaptureService`, panels, and settings). Execution follows two hard quality gates before UI/feature buildout: (1) an interactive zero-dependency HTML prototype signed off by the user, and (2) a Day-1 macOS 26.6.2 technical verification spike (S1–S4).

**Tech Stack:** Swift 6.4 (`strict concurrency`), SwiftUI, AppKit (`NSStatusItem`, `NSPanel`, `NSWorkspace`, `NSEvent`), ApplicationServices (`AXUIElement`), ScreenCaptureKit (`SCScreenshotManager`, opt-in only), ServiceManagement (`SMAppService`), XcodeGen, Sparkle 2, KeyboardShortcuts, Swift Testing (`import Testing`), External-Disk Offload (`offload-run` + `/Volumes/SheetMileBuild/Staging/MenuClear-macos`).

**Spec:** `docs/superpowers/specs/2026-12-13-menuclear-design.md`

---

## Global Constraints

- **Deployment Floor:** `MACOSX_DEPLOYMENT_TARGET = 15.0`; activate macOS 26 Tahoe Liquid Glass strictly behind `#available(macOS 26.0, *)` with `.ultraThinMaterial` fallback on macOS 15.
- **Zero Screen Recording Default (AG1):** Cold launch, onboarding, Tier 0 folding, Tier 1 Floating Bar, Command Palette, and Privacy Clear MUST NEVER initialize `ScreenCaptureKit` or call `CGRequestScreenCaptureAccess()`.
- **External Disk Build Policy:** NEVER run un-redirected `swift build` / `swift test` / `xcodebuild` writing caches or `DerivedData` to internal disk. Always wrap builds in `offload-run` and sync/stage APFS Xcode builds exclusively at `/Volumes/SheetMileBuild/Staging/MenuClear-macos` with `-derivedDataPath /Volumes/SheetMileBuild/Developer/DerivedData/MenuClear`.
- **Minimal Dependencies:** External SwiftPM dependencies are capped strictly at `Sparkle` and `KeyboardShortcuts`. Login item uses `SMAppService.mainApp`; CJK search uses native `CFStringTransform` + Unicode Hangul Chosung math.
- **Four Locales From Day 1:** Every user-facing string MUST live in `Localizable.xcstrings` covering `en`, `zh-Hans`, `ja`, and `ko`. Settings sidebar `minWidth >= 190pt`; zero truncated labels across all 4 languages.
- **No Unapproved Destructive Actions & Fail-Safe Reset (AG2):** Exiting or crashing MUST never leave spacers expanded; `applicationWillTerminate` resets all spacer widths to `0`.
- **Resource Budget (AG3):** Zero polling timers for AX scanning (event-driven + 500ms workspace debounce only); target idle RAM `< 35 MB`, idle CPU `< 0.2%`.
- **Visual Gate:** Do NOT write SwiftUI production view files until the user approves `prototypes/menuclear-prototype.html`.

---

## Review Focus

1. **Inverted Spacer Order Recovery:** User holds `⌘` and drags `alwaysHiddenSpacer` right of `mainToggleItem` or `privacySpacer` left of `mainToggleItem` → state machine detects inverted X-order, emits `.resetRequired`, and restores safe default order without hiding icons permanently. *(Pinned in Task 2)*
2. **Mid-Session Accessibility Revocation:** User revokes Accessibility in System Settings while MenuClear is running → Tier 1 operations catch `.apiDisabled`/untrusted status cleanly, downgrade trigger behavior to Tier 0 `expandedInline`, and never crash or loop. *(Pinned in Task 2 & Task 5)*
3. **Heterogeneous Multi-Monitor & Negative-Origin Coordinates:** MacBook Pro built-in screen has a notch while an external monitor sits to the left (`origin.x < 0`) with no notch → `FloatingBarPositioner` computes frame strictly within the active monitor's `visibleFrame`, respecting notch only on notched screens. *(Pinned in Task 2)*
4. **Adverse Multi-Script Search Input:** Whitespace-only queries, mixed CJK+English, halfwidth katakana (`ﾜｲﾌｧｲ`), pure Korean Chosung (`ㅋㅌ`), and regex metacharacters (`[vpn]*(a)`) → `FuzzySearchMatcher` never throws/crashes and returns deterministic ranked results (or recent+hidden items for blank queries). *(Pinned in Task 3)*
5. **Corrupt or Future-Version `config.json`:** Truncated JSON or `schemaVersion > 1` on disk → `AppConfigStore` preserves the unreadable file as `config.json.backup-<timestamp>` (never deletes user data) and boots cleanly with safe defaults. *(Pinned in Task 2)*

---

## File Structure

```text
.
├── prototypes/
│   └── menuclear-prototype.html                 # Task 0: Standalone 4-language interactive HTML prototype (macOS 26/15, Light/Dark)
├── scripts/
│   ├── build-macos.sh                           # Task 1: offload-run + fixed APFS staging (/Volumes/SheetMileBuild/Staging/MenuClear-macos)
│   └── package-dmg.sh                           # Task 8: Notarization-ready DMG & Sparkle appcast helper
├── project.yml                                  # Task 1: XcodeGen spec (MenuClearApp + MenuClearSpike + MenuClearCore local pkg)
├── Packages/MenuClearCore/
│   ├── Package.swift                            # Task 1: Swift 6 pure library + Swift Testing target
│   ├── Sources/MenuClearCore/
│   │   ├── Models/MenuBarModels.swift           # Task 2: MenuBarZone, MenuBarItemDescriptor, DisplayGeometry, SpacingPreset
│   │   ├── State/StatusBarStateMachine.swift    # Task 2: 5-state machine, spacer width calculation, order inversion detector
│   │   ├── Geometry/FloatingBarPositioner.swift # Task 2: Multi-monitor + notch-aware NSPanel frame calculator
│   │   ├── Config/AppConfigStore.swift          # Task 2: Versioned config.json persistence with non-destructive backup
│   │   ├── License/LicenseManager.swift         # Task 2: ProFeature, LicenseProviding, PublicBetaLicenseProvider, FeatureGate
│   │   ├── Search/FuzzySearchMatcher.swift      # Task 3: EN + zh-Hans Pinyin + ja Kana/Romaji + ko Chosung fuzzy ranker
│   │   └── Mapping/SystemItemSymbolMapper.swift # Task 3: ControlCenter/SystemUIServer -> Apple SF Symbol resolver
│   └── Tests/MenuClearCoreTests/
│       ├── StatusBarStateMachineTests.swift     # Task 2
│       ├── FloatingBarPositionerTests.swift     # Task 2
│       ├── AppConfigStoreTests.swift            # Task 2
│       ├── LicenseManagerTests.swift            # Task 2
│       ├── FuzzySearchMatcherTests.swift        # Task 3
│       └── SystemItemSymbolMapperTests.swift    # Task 3
├── Spike/MenuClearSpike/
│   └── SpikeRunner.swift                        # Task 1: macOS 26.6.2 S1-S4 live verification harness
└── App/MenuClearApp/
    ├── MenuClearApp.swift                       # Task 7: @main entry, AppDelegate wiring, Sparkle updater
    ├── Resources/
    │   ├── Info.plist                           # Task 1: LSUIElement=true, non-sandboxed metadata
    │   ├── MenuClear.entitlements               # Task 1: Hardened runtime, com.apple.security.app-sandbox=false
    │   └── Localizable.xcstrings                # Task 7: Full en, zh-Hans, ja, ko string catalog
    ├── Engines/
    │   ├── StatusBarSpacerEngine.swift          # Task 4: 5 NSStatusItems, autosaveNames, termination reset
    │   ├── TriggerMonitor.swift                 # Task 4: Hover/scroll/outside-click monitors + auto-collapse timer
    │   ├── SpacingPreferencesService.swift      # Task 4: NSGlobalDomain spacing read/write/reset
    │   ├── LoginItemService.swift               # Task 4: SMAppService.mainApp wrapper
    │   ├── AccessibilityCatalogEngine.swift     # Task 5: Event-driven AXExtrasMenuBar scanner + zone snapshot cache
    │   ├── ClickProxyOrchestrator.swift         # Task 5: Ephemeral reveal + AXPress / CGEvent click + cursor restore
    │   ├── PrivacyAutoDetector.swift            # Task 5: CGDisplayIsInMirrorSet + meeting/recording app watcher
    │   └── OptionalLiveIconCaptureService.swift # Task 6: Opt-in SCScreenshotManager single-frame crop + 2s cache
    ├── Coordinators/
    │   └── MenuClearCoordinator.swift           # Task 5 & 7: Bridges Core state machine, Engines, and UI Panels
    └── UI/
        ├── Theme/AdaptiveGlassStyle.swift       # Task 7: #available(macOS 26.0, *) Liquid Glass vs macOS 15 material
        ├── FloatingBar/FloatingBarPanelController.swift & FloatingBarView.swift  # Task 7
        ├── CommandPalette/CommandPaletteController.swift & CommandPaletteView.swift # Task 7
        ├── Onboarding/OnboardingWindowController.swift & OnboardingView.swift    # Task 7
        └── Settings/SettingsWindowController.swift & SettingsViews.swift         # Task 7 (5 sidebar tabs)
```

---

## Tasks

### Task 0: Interactive Zero-Dependency HTML Visual Prototype (Mandatory Visual Gate)

**Files:**
- Create: `prototypes/menuclear-prototype.html`

**Interfaces:**
- Produces: Approved visual reference (surface material, typography scale, spacing rhythm, 4-language copy fit, icon density, interaction choreography) consumed by Task 7 SwiftUI implementation.

- [ ] **Step 1: Build single-file zero-dependency `prototypes/menuclear-prototype.html`**
  - Must use crisp inline SVG optical icons modeled on SF Symbols (zero emoji UI icons, zero external CDN dependencies).
  - Top simulation toolbar with live toggles: **Theme** (`Light` / `Dark`), **OS Material** (`macOS 26 Liquid Glass` / `macOS 15 Sequoia`), **Language** (`EN` / `简中` / `日本語` / `한국어`), and **Display Mode** (`MacBook Notch` / `External 4K`).
  - Interactive macOS desktop canvas covering all 4 spec screens:
    1. **Menu Bar with MacBook Notch**: interactive `Collapsed`, `Inline Expand`, `⌥+Click Reorder Mode (⌘+Drag preview)`, and `⌘⇧P Privacy Clear` (`15%` dim exit dot). Supports click, hover-delay toggle, and scroll-wheel over menu bar.
    2. **Liquid Glass Floating Bar**: anchors below icon or centered under Notch, single-row / auto-2-row wrap, hover tooltip with live status subtitle, click / right-click context simulation, Privacy Clear & Search quick buttons.
    3. **Command Palette (`⌘⇧M`)**: real keyboard-navigable (`↑/↓/Enter/Esc`) search across mock apps supporting EN / Chinese Pinyin / Japanese Kana / Korean Chosung demo matches.
    4. **Native 5-Tab Settings Window (`min-width ≥ 190px` sidebar)**: General, Bar & Search (with item catalog & alias editor), Privacy Clear, Spacing (live top-bar icon spacing preview), Advanced & Privacy (Permission Health Dashboard showing `Screen Recording: Never Requested`, optional live-pixel toggle with consent card, Public Beta badge).

- [ ] **Step 2: Self-verify prototype in headless browser across all 4 languages & themes**
  - Open `file:///Volumes/T7%20Shield/MyDocument/menu%20clear/prototypes/menuclear-prototype.html` via `ego-browser` (or headless Chromium), capture screenshots in `EN`, `zh-Hans`, `ja`, `ko` (both Light & Dark Liquid Glass), and inspect every screenshot with `read_file` to verify zero label clipping, zero overflow, and crisp contrast.

- [ ] **Step 3: Present prototype to user and obtain explicit visual sign-off**
  - Stop and wait for user feedback/approval on `prototypes/menuclear-prototype.html` before writing any SwiftUI production views in Task 7.

---

### Task 1: Repository Init, External-Disk Build Harness, Core Package Scaffold & Day-1 Tahoe Spike (S1–S4)

**Files:**
- Create: `.gitignore`
- Create: `scripts/build-macos.sh`
- Create: `Packages/MenuClearCore/Package.swift`
- Create: `project.yml`
- Create: `App/MenuClearApp/MenuClearApp.swift` (minimal `@main` stub so `MenuClearApp` compiles from Task 1 onward; wired in Task 7)
- Create: `App/MenuClearApp/Resources/Info.plist`
- Create: `App/MenuClearApp/Resources/MenuClear.entitlements`
- Create: `Spike/MenuClearSpike/SpikeRunner.swift`

**Interfaces:**
- Produces:
  - `./scripts/build-macos.sh [test-core|build-spike|build-app]` (enforces `offload-run` + `/Volumes/SheetMileBuild/Staging/MenuClear-macos` APFS sync).
  - Empty compilable `MenuClearCore` library module (`macOS(.v15)`, Swift 6) and `MenuClearSpike` runnable macOS verification app.

- [ ] **Step 1: Initialize Git repo & write `.gitignore` + `scripts/build-macos.sh`**
  - `.gitignore` excludes `.build/`, `*.xcodeproj/`, `DerivedData/`, `.DS_Store`, `._*`.
  - `scripts/build-macos.sh` checks `/Volumes/SheetMileBuild` mount, syncs repo cleanly with `rsync --delete` (excluding `.git`, `._*`) to `/Volumes/SheetMileBuild/Staging/MenuClear-macos`, executes `xcodegen generate` + `swift test` / `xcodebuild` via `offload-run` with `-derivedDataPath /Volumes/SheetMileBuild/Developer/DerivedData/MenuClear`.

- [ ] **Step 2: Create `Packages/MenuClearCore/Package.swift`, `project.yml`, minimal `App/MenuClearApp/MenuClearApp.swift` stub, `Info.plist`, and `MenuClear.entitlements`**
  - `Package.swift`: `swift-tools-version: 6.0`, platforms `[.macOS(.v15)]`, targets `MenuClearCore` + `MenuClearCoreTests` (using Swift Testing).
  - `project.yml`: defines `MenuClearApp` (`LSUIElement: true`, `com.menuclear.app`, `MACOSX_DEPLOYMENT_TARGET: 15.0`, packages `Sparkle` + `KeyboardShortcuts` + local `MenuClearCore`) and `MenuClearSpike` (standalone zero-dependency macOS 26.6.2 spike app).
  - `MenuClear.entitlements`: `com.apple.security.app-sandbox = false`.

- [ ] **Step 3: Implement `Spike/MenuClearSpike/SpikeRunner.swift` verifying S1–S4 on macOS 26.6.2**
  - S1: creates `mainToggleItem` + `hiddenSpacer` + `alwaysHiddenSpacer`, toggles `length = 10_000` <-> `18` <-> `0`, logs frame coordinates, resets all widths to `0` on `applicationWillTerminate`.
  - S2: checks `AXIsProcessTrusted()`; enumerates `AXExtrasMenuBar` across `NSWorkspace.shared.runningApplications` + `ControlCenter` + `SystemUIServer`; writes structured diagnostic report to stdout/file listing discovered PIDs, bundle IDs, `AXIdentifier`, `AXTitle`, and `AXFrame`.
  - S3: triggers one hidden item via temporary spacer collapse (`30–60ms`) + `AXPress`/synthetic `CGEvent` click and logs whether its window/menu surfaced at an on-screen `x > 0`.
  - S4: confirms `CGPreflightScreenCaptureAccess()` is never prompted during S1–S3; provides an explicit opt-in CLI/button test for `SCScreenshotManager.captureImage` latency measurement (`< 80ms`).

- [ ] **Step 4: Build & execute S1–S4 Spike on this macOS 26.6.2 machine**
  - Run: `./scripts/build-macos.sh test-core && ./scripts/build-macos.sh build-spike`
  - Launch `MenuClearSpike.app`, run S1–S4 verification, record concrete findings (especially macOS 26 menu bar host process names & Click-Proxy timing) into `docs/superpowers/specs/2026-12-13-tahoe-spike-report.md`.
  - Expected: S1–S4 PASS (or fallback adjustment recorded explicitly before Task 4/5).

- [ ] **Step 5: Commit**
  - `git add .gitignore scripts/build-macos.sh Packages/MenuClearCore/Package.swift project.yml App/MenuClearApp Spike docs/superpowers/specs/2026-12-13-tahoe-spike-report.md`
  - `git commit -m "chore: scaffold MenuClearCore, XcodeGen project, offload build harness, and macOS 26 spike"`

---

### Task 2: `MenuClearCore` — State Machine, Multi-Monitor Geometry, Config Store & License Gate

**Files:**
- Create: `Packages/MenuClearCore/Sources/MenuClearCore/Models/MenuBarModels.swift`
- Create: `Packages/MenuClearCore/Sources/MenuClearCore/State/StatusBarStateMachine.swift`
- Create: `Packages/MenuClearCore/Sources/MenuClearCore/Geometry/FloatingBarPositioner.swift`
- Create: `Packages/MenuClearCore/Sources/MenuClearCore/Config/AppConfigStore.swift`
- Create: `Packages/MenuClearCore/Sources/MenuClearCore/License/LicenseManager.swift`
- Test: `Packages/MenuClearCore/Tests/MenuClearCoreTests/StatusBarStateMachineTests.swift`
- Test: `Packages/MenuClearCore/Tests/MenuClearCoreTests/FloatingBarPositionerTests.swift`
- Test: `Packages/MenuClearCore/Tests/MenuClearCoreTests/AppConfigStoreTests.swift`
- Test: `Packages/MenuClearCore/Tests/MenuClearCoreTests/LicenseManagerTests.swift`

**Interfaces:**
- Produces:
  - `enum MenuBarZone: String, Codable, Sendable { case visible, hidden, alwaysHidden, privacySafe, unknown }`
  - `struct MenuBarItemDescriptor: Identifiable, Hashable, Codable, Sendable`
  - `enum BarExpansionState: Equatable, Sendable { case collapsed, expandedInline, expandedFloating, reordering, privacyCleared }`
  - `struct SpacerLayout: Equatable, Sendable { let hiddenWidth: CGFloat; let alwaysHiddenWidth: CGFloat; let privacyWidth: CGFloat; let privacyExitDotWidth: CGFloat; let lockHoverTriggers: Bool }`
  - `struct SpacerXPositions: Equatable, Sendable { let alwaysHiddenX: CGFloat; let hiddenX: CGFloat; let mainToggleX: CGFloat; let privacySpacerX: CGFloat; let privacyExitX: CGFloat }`
  - `struct StatusBarStateMachine: Sendable` with `mutating func transition(_ event: StatusBarEvent) -> StatusBarTransitionResult` and `static func validateSpacerOrder(_ positions: SpacerXPositions) -> SpacerOrderValidation`
  - `struct DisplayGeometry: Equatable, Sendable` + `FloatingBarPositioner.frame(panelSize:anchorX:alignment:display:) -> CGRect`
  - `struct AppConfig: Codable, Equatable, Sendable` (`schemaVersion = 1`) + `final class AppConfigStore` (`load() -> AppConfigLoadResult`, `save(_:) throws`)
  - `enum ProFeature: String, CaseIterable, Sendable`, `enum LicenseStatus: Equatable, Sendable`, `protocol LicenseProviding: Sendable`, `struct PublicBetaLicenseProvider: LicenseProviding`, `struct FeatureGate: Sendable`

- [ ] **Step 1: Write failing Swift Testing unit tests covering all 4 modules + Review Focus items #1, #2, #3, #5**
  - `StatusBarStateMachineTests`:
    - `testDefaultCollapsedSpacerWidths` (`hiddenWidth == 10_000`, `alwaysHiddenWidth == 10_000`, `privacyWidth == 0`, `privacyExitDotWidth == 0`)
    - `testToggleUsesFloatingBarWhenProAndAccessibilityGranted`
    - `testGracefulDowngradeWhenAccessibilityRevoked` *(Review Focus #2)*: calling toggle/floating while `hasAccessibility == false` transitions smoothly to `.expandedInline` without error state
    - `testPrivacyClearExpandsPrivacySpacerAndLocksHover` (`privacyWidth == 10_000`, `privacyExitDotWidth == 16`, `lockHoverTriggers == true`, hover event ignored while in `.privacyCleared`)
    - `testDetectsAndRecoversInvertedSpacerOrder` *(Review Focus #1)*: `alwaysHiddenX > mainToggleX` or `privacySpacerX < mainToggleX` returns `.inverted(reason:)`
    - `testTerminationStateResetsAllSpacersToZero`
  - `FloatingBarPositionerTests`:
    - `testNotchCenteredAlignmentAvoidsNotchTopInset`
    - `testFloatingBarClampsInsideNegativeOriginExternalDisplay` *(Review Focus #3)*: external monitor at `x = -2560, width = 2560, notchHeight = 0` clamps panel strictly inside `visibleFrame` with `6pt` top gap
  - `AppConfigStoreTests`:
    - `testRoundTripSaveAndLoadConfigV1`
    - `testCorruptConfigFallsBackWithoutDeletingFile` *(Review Focus #5)*: writes malformed JSON, verifies `load()` returns `.recoveredDefault(backupURL:)` and original bytes remain intact at `backupURL`
    - `testFutureSchemaVersionTriggersSafeBackupAndDefaults` *(Review Focus #5)*
  - `LicenseManagerTests`:
    - `testPublicBetaUnlocksAllProFeatures`
    - `testFreeTierLocksProFeaturesAndAllowsCore`

- [ ] **Step 2: Run tests to verify they fail**
  - Run: `./scripts/build-macos.sh test-core`
  - Expected: FAIL (missing symbols).

- [ ] **Step 3: Implement `MenuBarModels.swift`, `StatusBarStateMachine.swift`, `FloatingBarPositioner.swift`, `AppConfigStore.swift`, and `LicenseManager.swift`**
  - Keep all types `Sendable` under Swift 6 strict concurrency; zero AppKit imports inside `MenuClearCore` (use `CoreGraphics`/`Foundation` only).

- [ ] **Step 4: Run tests to verify all pass**
  - Run: `./scripts/build-macos.sh test-core`
  - Expected: All Task 2 tests PASS.

- [ ] **Step 5: Commit**
  - `git add Packages/MenuClearCore`
  - `git commit -m "feat(core): add state machine, notch geometry, safe config store, and license gate"`

---

### Task 3: `MenuClearCore` — 4-Language CJK+English Fuzzy Search & System Icon Mapper

**Files:**
- Create: `Packages/MenuClearCore/Sources/MenuClearCore/Search/FuzzySearchMatcher.swift`
- Create: `Packages/MenuClearCore/Sources/MenuClearCore/Mapping/SystemItemSymbolMapper.swift`
- Test: `Packages/MenuClearCore/Tests/MenuClearCoreTests/FuzzySearchMatcherTests.swift`
- Test: `Packages/MenuClearCore/Tests/MenuClearCoreTests/SystemItemSymbolMapperTests.swift`

**Interfaces:**
- Consumes: `MenuBarItemDescriptor`, `MenuBarZone` from Task 2.
- Produces:
  - `struct SearchRankedItem: Equatable, Sendable { let item: MenuBarItemDescriptor; let score: Int }`
  - `struct FuzzySearchMatcher: Sendable` with `func rank(items: [MenuBarItemDescriptor], query: String, recentIDs: [String]) -> [SearchRankedItem]` and `static func koreanChosung(of text: String) -> String`
  - `struct SystemItemSymbolMapper: Sendable` with `static func symbolName(for item: MenuBarItemDescriptor) -> String?`

- [ ] **Step 1: Write failing tests covering EN, zh-Hans, ja, ko + Review Focus #4**
  - `FuzzySearchMatcherTests`:
    - `testEnglishAcronymAndPrefixRanking` (`"vs"` matches `"Visual Studio Code"`)
    - `testChinesePinyinFullAndInitials` (`"wx"` and `"weixin"` both match `"微信"`)
    - `testJapaneseHiraganaKatakanaHalfwidthAndRomaji` (`"わいふぁい"`, `"ﾜｲﾌｧｲ"`, `"waifai"` match `"ワイファイ"` / `"Wi-Fi"`)
    - `testKoreanChosungAndSyllableMatch` (`"ㅋㅌ"` matches `"카카오톡"`, `"ㅂㅌㄹ"` matches `"배터리"`)
    - `testCustomAliasOutranksSubstring` (alias `"梯子"` matches `"Surge"`)
    - `testMixedCJKPunctuationAndWhitespaceQueries` *(Review Focus #4)*: `"   "` returns up to 3 recent items followed by hidden items; `"[vpn]*(a)"` never crashes
  - `SystemItemSymbolMapperTests`:
    - `testMapsCoreControlCenterIdentifiersToSFSymbols` (Wi-Fi -> `wifi`, Bluetooth -> `wave.3.right` / `bolt.horizontal`, Battery -> `battery.100`, Sound -> `speaker.wave.2`, Focus -> `moon.fill`, Screen Mirroring -> `rectangle.on.rectangle`, VPN -> `lock.shield`, Input Source -> `globe`)
    - `testReturnsNilForThirdPartyAppItems`

- [ ] **Step 2: Run tests to verify failure**
  - Run: `./scripts/build-macos.sh test-core`
  - Expected: FAIL.

- [ ] **Step 3: Implement `FuzzySearchMatcher.swift` and `SystemItemSymbolMapper.swift`**
  - Use `CFStringTransform` (`kCFStringTransformToLatin`, `kCFStringTransformStripDiacritics`, `kCFStringTransformHiraganaKatakana`, `kCFStringTransformFullwidthHalfwidth`) and 19-consonant Unicode Hangul Chosung decomposition (`0xAC00...0xD7A3`, index `(scalar - 0xAC00) / 588`).

- [ ] **Step 4: Run tests to verify all pass**
  - Run: `./scripts/build-macos.sh test-core`
  - Expected: All Task 2 & Task 3 tests PASS.

- [ ] **Step 5: Commit**
  - `git add Packages/MenuClearCore`
  - `git commit -m "feat(core): add 4-language CJK fuzzy search matcher and system SF Symbol mapper"`

---

### Task 4: `MenuClearApp` — Tier 0 Engine (`StatusBarSpacerEngine`, `TriggerMonitor`, `SpacingPreferencesService`, `LoginItemService`)

**Files:**
- Create: `App/MenuClearApp/Engines/StatusBarSpacerEngine.swift`
- Create: `App/MenuClearApp/Engines/TriggerMonitor.swift`
- Create: `App/MenuClearApp/Engines/SpacingPreferencesService.swift`
- Create: `App/MenuClearApp/Engines/LoginItemService.swift`

**Interfaces:**
- Consumes: `SpacerLayout`, `BarExpansionState`, `SpacingPreset`, `StatusBarStateMachine.validateSpacerOrder(...)` from Task 2.
- Produces:
  - `@MainActor final class StatusBarSpacerEngine` (`apply(_ layout: SpacerLayout, state: BarExpansionState)`, `anchorScreenAndX() -> (NSScreen, CGFloat)?`, `currentSpacerXPositions() -> SpacerXPositions?`, `resetAllForTermination()`, callbacks `onMainLeftClick`, `onMainOptionClick`, `onMainRightClick`, `onPrivacyExitClick`)
  - `@MainActor final class TriggerMonitor` (`configure(hoverEnabled:hoverDelayMs:scrollEnabled:autoCollapseSeconds:)`, `setLocked(_:)`, callbacks `onTriggerExpand`, `onTriggerCollapse`, `onOutsideClick`)
  - `struct SpacingPreferencesService: Sendable` (`currentPreset() -> SpacingPreset`, `apply(_ preset: SpacingPreset) throws`, `resetToSystemDefault() throws`, `refreshSystemMenuBar() throws`)
  - `struct LoginItemService: Sendable` (`var isEnabled: Bool`, `func setEnabled(_ enabled: Bool) throws`)

- [ ] **Step 1: Implement `StatusBarSpacerEngine.swift` using Spike S1 verified parameters**
  - Manages the 5 `NSStatusItem`s with stable `autosaveName`s (`menuclear.spacer.alwaysHidden`, `menuclear.spacer.hidden`, `menuclear.main`, `menuclear.spacer.privacy`, `menuclear.privacy.exit`).
  - Handles left-click, `⌥+click` (reorder mode), right-click (context menu), and `15%`-opacity exit dot click in Privacy Clear mode.
  - `resetAllForTermination()` sets every spacer `length = 0` and removes status items from `NSStatusBar.system`.

- [ ] **Step 2: Implement `TriggerMonitor.swift`**
  - Uses global `NSEvent` monitors (`.mouseMoved`, `.scrollWheel`, `.leftMouseDown`, `.rightMouseDown`) filtered strictly to top menu bar Y-band; zero screen capture APIs.
  - Implements debounced hover delay (`150–400ms`), auto-collapse countdown (`3s/5s/10s/manual`), and lock override during `.privacyCleared`.

- [ ] **Step 3: Implement `SpacingPreferencesService.swift` and `LoginItemService.swift`**
  - Reads/writes `NSStatusItemSpacing` & `NSStatusItemSelectionPadding` in `UserDefaults.globalDomain` via `CFPreferencesSetAppValue(..., kCFPreferencesAnyApplication)` + `CFPreferencesAppSynchronize`; `resetToSystemDefault()` removes both keys cleanly (`nil`).
  - `LoginItemService` wraps `SMAppService.mainApp.register()` / `.unregister()`.

- [ ] **Step 4: Build `MenuClearApp` via offload harness to verify clean Swift 6 compilation**
  - Run: `./scripts/build-macos.sh build-app`
  - Expected: BUILD SUCCEEDED with 0 concurrency warnings.

- [ ] **Step 5: Commit**
  - `git add App/MenuClearApp/Engines/StatusBarSpacerEngine.swift App/MenuClearApp/Engines/TriggerMonitor.swift App/MenuClearApp/Engines/SpacingPreferencesService.swift App/MenuClearApp/Engines/LoginItemService.swift`
  - `git commit -m "feat(app): implement Tier 0 spacer engine, trigger monitor, spacing, and login item services"`

---

### Task 5: `MenuClearApp` — Tier 1 Engine (`AccessibilityCatalogEngine`, `ClickProxyOrchestrator`, `PrivacyAutoDetector`)

**Files:**
- Create: `App/MenuClearApp/Engines/AccessibilityCatalogEngine.swift`
- Create: `App/MenuClearApp/Engines/ClickProxyOrchestrator.swift`
- Create: `App/MenuClearApp/Engines/PrivacyAutoDetector.swift`
- Create: `App/MenuClearApp/Coordinators/MenuClearCoordinator.swift`

**Interfaces:**
- Consumes: `MenuBarItemDescriptor`, `StatusBarStateMachine`, `StatusBarSpacerEngine`, `TriggerMonitor`, `AppConfigStore`, `FeatureGate`, `SystemItemSymbolMapper`.
- Produces:
  - `@MainActor final class AccessibilityCatalogEngine` (`var isTrusted: Bool`, `func requestPermissionIfNeeded()`, `func scanMenuBarItems(spacers: SpacerXPositions?, aliases: [String: String]) -> [MenuBarItemDescriptor]`, `func icon(for item: MenuBarItemDescriptor) -> NSImage`)
  - `@MainActor final class ClickProxyOrchestrator` (`func trigger(item: MenuBarItemDescriptor, rightClick: Bool, spacerEngine: StatusBarSpacerEngine) async -> ClickProxyOutcome`)
  - `@MainActor final class PrivacyAutoDetector` (`func configure(enabled: Bool, mirrorAutoClear: Bool, watchedBundleIDs: Set<String>)`, callback `onAutoPrivacyChanged: (Bool) -> Void`)
  - `@MainActor @Observable final class MenuClearCoordinator` (single source of truth for UI surfaces)

- [ ] **Step 1: Implement `AccessibilityCatalogEngine.swift` incorporating Spike S2 host process list**
  - Scans `AXExtrasMenuBar` across running GUI/Accessory apps + `ControlCenter` + `SystemUIServer` (+ any macOS 26 host confirmed in Spike S2).
  - Maintains an in-memory + persisted zone snapshot cache so items pushed off-screen retain accurate `.hidden` vs `.alwaysHidden` classification.
  - Subscribes to `NSWorkspace.didLaunchApplicationNotification` / `didTerminateApplicationNotification` with 500ms debounce — zero polling timers.
  - Resolves display icon via `SystemItemSymbolMapper` (SF Symbol template image) or `NSRunningApplication.icon` (never touches ScreenCaptureKit).

- [ ] **Step 2: Implement `ClickProxyOrchestrator.swift` incorporating Spike S3 timings**
  - For visible items: triggers `AXPress` / `AXShowMenu` directly.
  - For hidden items: executes Smart Ephemeral Reveal (temporarily shrinks spacer -> awaits settled `AXPosition` within visible menu bar bounds -> performs `AXPress` or synthetic `CGEvent` left/right click with instant cursor restoration -> watches menu dismissal to auto-collapse spacer).
  - Handles mid-session Accessibility revocation by returning `.permissionRevoked` cleanly *(Review Focus #2)*.

- [ ] **Step 3: Implement `PrivacyAutoDetector.swift` & `MenuClearCoordinator.swift`**
  - Registers `CGDisplayRegisterReconfigurationCallback` checking `CGDisplayIsInMirrorSet` and observes `NSWorkspace` running apps against user-selected meeting/recording bundle IDs (Zoom, Teams, FaceTime, OBS, Loom, Screen Studio, CleanShot X, QuickTime).
  - `MenuClearCoordinator` wires `StatusBarStateMachine`, `StatusBarSpacerEngine`, `TriggerMonitor`, `AccessibilityCatalogEngine`, `ClickProxyOrchestrator`, `PrivacyAutoDetector`, and `FeatureGate`.

- [ ] **Step 4: Compile & smoke-verify clean build**
  - Run: `./scripts/build-macos.sh build-app`
  - Expected: BUILD SUCCEEDED with 0 errors.

- [ ] **Step 5: Commit**
  - `git add App/MenuClearApp/Engines/AccessibilityCatalogEngine.swift App/MenuClearApp/Engines/ClickProxyOrchestrator.swift App/MenuClearApp/Engines/PrivacyAutoDetector.swift App/MenuClearApp/Coordinators/MenuClearCoordinator.swift`
  - `git commit -m "feat(app): implement Tier 1 accessibility catalog, click proxy, privacy auto-detector, and coordinator"`

---

### Task 6: `MenuClearApp` — Tier 2 Opt-In Live Pixel Icon Capture (`OptionalLiveIconCaptureService`)

**Files:**
- Create: `App/MenuClearApp/Engines/OptionalLiveIconCaptureService.swift`

**Interfaces:**
- Consumes: `MenuBarItemDescriptor` from Task 2, `FeatureGate` from Task 2.
- Produces:
  - `@MainActor final class OptionalLiveIconCaptureService` (`var isEnabledByUser: Bool`, `var hasSystemPermission: Bool`, `func requestPermissionAfterExplicitConsent() -> Bool`, `func captureLiveIcons(for items: [MenuBarItemDescriptor], on screen: NSScreen) async -> [String: NSImage]`)

- [ ] **Step 1: Implement strictly lazy `OptionalLiveIconCaptureService.swift`**
  - When `isEnabledByUser == false`, `captureLiveIcons` returns `[:]` immediately without touching `CGPreflightScreenCaptureAccess` or `ScreenCaptureKit`.
  - When enabled and permitted, calls `SCScreenshotManager.captureImage(contentFilter:configuration:)` for the menu bar strip only, crops each item's `AXFrame`, caches results for `2.0s`, and silently returns `[:]` (falling back to Tier 1) on any permission loss or capture error.

- [ ] **Step 2: Build & verify zero ScreenCaptureKit calls on default launch path**
  - Run: `./scripts/build-macos.sh build-app`
  - Inspect code references (`rg -n "ScreenCaptureKit|CGRequestScreenCaptureAccess|SCScreenshotManager" App/`) to confirm every call sits strictly behind `isEnabledByUser` consent gate.

- [ ] **Step 3: Commit**
  - `git add App/MenuClearApp/Engines/OptionalLiveIconCaptureService.swift`
  - `git commit -m "feat(app): add opt-in ScreenCaptureKit single-frame icon capture with Tier-1 fallback"`

---

### Task 7: `MenuClearApp` — Native Adaptive Liquid Glass UI Surfaces & 4-Language Localization

*(Blocked until Task 0 `prototypes/menuclear-prototype.html` is approved by the user.)*

**Files:**
- Modify: `App/MenuClearApp/MenuClearApp.swift` (replace Task 1 stub with full `AppDelegate`, Sparkle, and `KeyboardShortcuts` wiring)
- Create: `App/MenuClearApp/Resources/Localizable.xcstrings`
- Create: `App/MenuClearApp/UI/Theme/AdaptiveGlassStyle.swift`
- Create: `App/MenuClearApp/UI/FloatingBar/FloatingBarPanelController.swift`
- Create: `App/MenuClearApp/UI/FloatingBar/FloatingBarView.swift`
- Create: `App/MenuClearApp/UI/CommandPalette/CommandPaletteController.swift`
- Create: `App/MenuClearApp/UI/CommandPalette/CommandPaletteView.swift`
- Create: `App/MenuClearApp/UI/Onboarding/OnboardingWindowController.swift`
- Create: `App/MenuClearApp/UI/Onboarding/OnboardingView.swift`
- Create: `App/MenuClearApp/UI/Settings/SettingsWindowController.swift`
- Create: `App/MenuClearApp/UI/Settings/SettingsViews.swift`

**Interfaces:**
- Consumes: `MenuClearCoordinator` (Task 5), `FloatingBarPositioner` (Task 2), `FuzzySearchMatcher` (Task 3), `OptionalLiveIconCaptureService` (Task 6), `SpacingPreferencesService` & `LoginItemService` (Task 4), `KeyboardShortcuts`, `Sparkle`.
- Produces: Complete launchable `MenuClear.app` matching the approved HTML prototype across `en`, `zh-Hans`, `ja`, and `ko`.

- [ ] **Step 1: Implement `AdaptiveGlassStyle.swift` & `Localizable.xcstrings` (`en`, `zh-Hans`, `ja`, `ko`)**
  - `AdaptiveGlassStyle`: applies `.glassEffect(.regular, in: ...)` under `#available(macOS 26.0, *)` and `.ultraThinMaterial` + `0.5pt` specular hairline border on macOS 15.
  - Populate every UI string, tooltip, permission explanation, onboarding step, and settings label in `Localizable.xcstrings` across all 4 locales.

- [ ] **Step 2: Implement `FloatingBarPanelController` + `FloatingBarView` & `CommandPaletteController` + `CommandPaletteView`**
  - Both use borderless `.nonactivatingPanel` (`NSPanel`, `.statusBar` level, `[.canJoinAllSpaces, .fullScreenAuxiliary, .transient]`).
  - Floating Bar: single-row / auto-2-row grid, hover tooltips, left/right-click proxy trigger, Privacy Clear + Search quick buttons, smooth spring animation.
  - Command Palette (`⌘⇧M`): instant focus text field, live 4-language fuzzy ranking, `↑/↓/↵/⇧↵/Esc` keyboard control.

- [ ] **Step 3: Implement 3-Step `OnboardingView` & 5-Tab `SettingsViews` + `MenuClearApp.swift`**
  - Onboarding: Step 1 interactive `⌘+Drag` visual guide (0 permissions), Step 2 optional Accessibility card with explicit "Never requests Screen Recording" guarantee + Skip button, Step 3 default shortcuts (`⌘⇧M`, `⌘⇧P`).
  - Settings (`NavigationSplitView` sidebar `minWidth: 196pt`): General, Bar & Search (item catalog + alias editor + test trigger), Privacy Clear, Spacing (with confirmation before system bar refresh + Reset Default), Advanced & Privacy (Permission Health Dashboard, opt-in Live Pixel switch with consent modal, Public Beta badge + DEBUG Free/Pro preview switch, Reset/Diagnostics export).
  - `MenuClearApp.swift`: wires `AppDelegate`, `SPUStandardUpdaterController` (Sparkle), `KeyboardShortcuts` (`⌘⇧M`, `⌘⇧P`), and `applicationWillTerminate` fail-safe spacer reset.

- [ ] **Step 4: Build full `MenuClear.app` and verify zero compiler/localization warnings**
  - Run: `./scripts/build-macos.sh build-app`
  - Expected: BUILD SUCCEEDED cleanly.

- [ ] **Step 5: Commit**
  - `git add App/MenuClearApp`
  - `git commit -m "feat(ui): implement Liquid Glass Floating Bar, Command Palette, Onboarding, Settings, and 4-language catalog"`

---

### Task 8: Live macOS 26.6.2 QA Acceptance, 4-Language Visual Audit & Distribution Packaging

**Files:**
- Create: `scripts/package-dmg.sh`
- Create: `distribution/menuclear.rb` (Homebrew Cask template)
- Create: `docs/superpowers/specs/2026-12-13-v1-qa-report.md`

**Interfaces:**
- Produces: Verified Release `.app`, QA evidence report, and distribution templates ready for Apple Developer ID signing/notarization.

- [ ] **Step 1: Run full automated unit test suite**
  - Run: `./scripts/build-macos.sh test-core`
  - Expected: 100% PASS across all `MenuClearCoreTests`.

- [ ] **Step 2: Live verification on this macOS 26.6.2 machine**
  - Launch Release `MenuClear.app` from `/Volumes/SheetMileBuild/Developer/DerivedData/MenuClear/Build/Products/Release/MenuClear.app`.
  - Verify via live command & visual inspection:
    1. Cold launch triggers **ZERO** Screen Recording permission prompt (confirm via `tccutil`/TCC status & UI audit).
    2. Measure idle RAM (`ps -o rss,pcpu -p <pid>`): confirm `< 35 MB` RAM and `< 0.2%` idle CPU.
    3. Verify three-zone fold/expand, Floating Bar, `⌘⇧M` Search (EN/zh/ja/ko queries), `⌘⇧P` Privacy Clear (`privacySpacer` hides Visible apps & leaves dim exit dot), and clean termination spacer reset.
    4. Launch app under `-AppleLanguages "(en)"`, `"(zh-Hans)"`, `"(ja)"`, `"(ko)"` and inspect Settings + Floating Bar screenshots to confirm zero truncation or overlap.

- [ ] **Step 3: Create `scripts/package-dmg.sh` & `distribution/menuclear.rb` (non-publishing templates)**
  - `package-dmg.sh`: builds Release `.app` on `/Volumes/SheetMileBuild`, packages DMG via `hdiutil`, includes commented/env-gated `codesign --options runtime` + `xcrun notarytool submit` + Sparkle `generate_appcast` steps (never executes live production upload without explicit user authorization).
  - Record all verified metrics and screenshots/paths in `docs/superpowers/specs/2026-12-13-v1-qa-report.md`.

- [ ] **Step 4: Commit**
  - `git add scripts/package-dmg.sh distribution/menuclear.rb docs/superpowers/specs/2026-12-13-v1-qa-report.md`
  - `git commit -m "chore(release): add DMG packaging harness, Homebrew cask template, and v1.0 QA report"`
