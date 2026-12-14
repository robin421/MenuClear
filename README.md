<p align="center">
  <img src="App/MenuClearApp/Resources/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" width="96" height="96" alt="MenuClear App Icon" />
</p>

<h1 align="center">MenuClear</h1>

<p align="center">
  <strong>Zero-Screen-Recording Native macOS Menu Bar Manager with Liquid Glass Floating Drawer</strong><br/>
  零录屏权限原生 macOS 菜单栏管理工具 · 固定按钮零闪烁抽屉 · 可视化拖拽编排与排序
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-15%20Sequoia%20%7C%2026%20Tahoe-0284C7?style=flat-square" alt="macOS 15+" />
  <img src="https://img.shields.io/badge/Swift-6.0%20Strict%20Concurrency-F05138?style=flat-square" alt="Swift 6" />
  <img src="https://img.shields.io/badge/Screen%20Recording-Zero%20by%20Default-22C55E?style=flat-square" alt="Zero Screen Recording" />
  <img src="https://img.shields.io/badge/Languages-EN%20%7C%20%E4%B8%AD%E6%96%87%20%7C%20%E6%97%A5%E6%9C%AC%E8%AA%9E%20%7C%20%ED%95%9C%EA%B5%AD%EC%96%B4-06B6D4?style=flat-square" alt="4 Languages" />
  <img src="https://img.shields.io/badge/License-MIT-gray?style=flat-square" alt="MIT License" />
</p>

---

## Screenshots

<p align="center">
  <img src="docs/assets/floating-drawer.png" width="520" alt="MenuClear Liquid Glass Floating Drawer" />
</p>
<p align="center"><em>Instant (~35 ms) Liquid Glass Floating Drawer beneath the MacBook Notch — click ⊞, click anywhere outside, press Esc, or tap × to dismiss.</em></p>

<p align="center">
  <img src="docs/assets/layout-workbench.png" width="760" alt="MenuClear Drag-and-Drop Layout Workbench" />
</p>
<p align="center"><em>Zero-stutter local draft drag-and-drop workbench across Visible / Hidden Drawer / Always Hidden zones with minimal batch Apply.</em></p>

---

## Highlights / 核心特性

- **Zero Screen Recording by Default（默认零录屏权限）**: Never triggers macOS Screen Recording prompts or the purple menu bar capture indicator. Core hiding works with **zero permissions**; Floating Drawer, Quick Search, and Drag-and-Drop Layout use **Accessibility only**.
- **Rock-Steady Fixed Button & ~35 ms Floating Drawer（固定按钮零闪烁秒开抽屉）**: No jittery hover flashing. Click the `⊞` menu bar icon to pop open a native macOS 26 Tahoe Liquid Glass (macOS 15 ultra-thin glass fallback) drawer in ~35 ms; close reliably via toggle click, outside click, `Esc`, or `×`.
- **Visual Drag-and-Drop Workbench with Batch Apply（本地草稿拖拽 + 统一提交）**: Drag icons smoothly across **Visible / Hidden Drawer / Always Hidden** and reorder freely in memory with zero cursor hijacking, then click **Apply Changes (`⌘↩`)** to sync in one LCS-minimal batch.
- **4-Language Fuzzy Quick Search (`⌘⇧M`)**: Search & trigger any menu bar item (even hidden ones) using English, Chinese Pinyin & initials, Japanese Hiragana/Katakana/Romaji, or Korean Chosung (`ㅋㅌ`).
- **One-Click Privacy Clear (`⌘⇧P`)**: Instantly clear the top menu bar before screen sharing or meetings (with optional auto-trigger on display mirroring or meeting apps).
- **Menu Bar Spacing Compression**: Compact / Ultra-Compact icon spacing presets (`NSStatusItemSpacing`) with 1-click restore.
- **Ultra-Lightweight Native Swift**: `~29 MB` idle memory footprint, `0.0%` idle CPU, zero Electron / zero third-party runtime dependencies.

## Permission Tiers / 隐私权限分级

| Tier | Permission | Capabilities |
| :--- | :--- | :--- |
| **Tier 0** | None (Zero permissions) | Collapse & hide menu bar items, One-Click Privacy Clear (`⌘⇧P`), Menu Bar Spacing Compression |
| **Tier 1** | Accessibility only | Liquid Glass Floating Drawer (`⊞`), Visual Drag-and-Drop Layout & Sort, 4-Language Quick Search (`⌘⇧M`), off-screen click proxy |
| **Tier 2** *(Optional)* | Screen Recording *(off by default)* | Strictly opt-in single-frame live pixel icon enhancement for dynamic meters (e.g., iStat Menus) |

---

## Installation / 安装方式

### Download DMG (Recommended)
1. Download the latest `MenuClear-1.0.0-beta.1.dmg` from **[GitHub Releases](https://github.com/robin421/MenuClear/releases)**.
2. Open the DMG and drag **MenuClear.app** into **Applications**.
3. Launch **MenuClear** from Applications.

> **First-Launch Gatekeeper Note (Public Beta)**  
> `v1.0.0-beta.1` is currently distributed as an open-source beta without an Apple Developer ID notarization stamp. If macOS displays a Gatekeeper warning when opening for the first time, run:
> ```bash
> xattr -cr /Applications/MenuClear.app
> ```
> or allow **MenuClear** under **System Settings → Privacy & Security**.

### System Requirements
- **macOS 15.0 (Sequoia)** or later
- Full native **Liquid Glass** surface & Notch-aware spacing verified on **macOS 26 (Tahoe)**

---

## Build from Source / 源码编译

Requirements: macOS 15+, Xcode 16+ (Swift 6.0+), and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
# 1. Run core unit tests (MenuClearCore — 33 Swift Testing tests)
swift test --package-path Packages/MenuClearCore

# 2. Generate Xcode project and build Release app
xcodegen generate --spec project.yml
xcodebuild -project MenuClear.xcodeproj -scheme MenuClearApp -configuration Release build
```

---

## Architecture

- `Packages/MenuClearCore/` — Pure Swift 6 domain package (state machine, Notch-safe floating geometry, LCS layout diff & sync planner, CJK fuzzy search matcher, config persistence, unit tests).
- `App/MenuClearApp/` — Native AppKit + SwiftUI application (`StatusBarSpacerEngine`, off-main-thread parallel `AccessibilityCatalogEngine`, `MenuBarDragReorderEngine`, `ClickProxyOrchestrator`, `FloatingBarPanelController`, `LayoutEditorView`, 4-language `Localizable.xcstrings`).
- `distribution/menuclear.rb` — Homebrew Cask formula template.

## License

MIT © 2026 MenuClear Contributors
