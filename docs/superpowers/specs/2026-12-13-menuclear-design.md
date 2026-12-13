# MenuClear v1.0 产品与系统设计文档

- **文档版本**：v1.0 Draft（待用户审批）
- **创建日期**：2026-12-13
- **产品名称**：MenuClear（可作研发代号，亦可直接作为正式品牌名）
- **目标平台**：macOS 15 Sequoia+（macOS 26 Tahoe 专属启用原生 Liquid Glass 材质）
- **分发形态**：非沙盒独立分发（Developer ID 签名 + 公证 DMG / Homebrew Cask / Sparkle 2 自动更新）
- **商业模式**：Freemium 免费增值（v1.0 公测全功能开放并预埋授权门禁接口，v1.1 接入 Lemon Squeezy / Paddle 一次性买断）

---

## 1. 产品意图与市场背景（Intent & Why）

### 1.1 为什么做 MenuClear
2025–2026 年 macOS 菜单栏工具赛道经历了一次明显洗牌：
- **老牌付费王者 Bartender**：静默易主引发了长期信任危机，且进入 macOS 26 Tahoe 后遭遇闪烁/兼容性震荡与付费升级摩擦。
- **开源主流 Ice 及其社区分支（Thaw / SaneBar）**：功能齐全，但深度依赖录屏权限（Screen Recording）进行图标像素截取与窗口搬运，在 macOS 15/26 强化隐私弹窗（定期提醒录屏）和 WindowServer 架构变化后，频繁出现「权限失效、列表空白、图标乱跳、高功耗」痛点。
- **新一代细分玩家（如 Lounge）**：证明了大量 Mac 用户最在意的不是堆砌 50 条复杂规则，而是**「不索要录屏权限的心理安全感 + 刘海屏优雅体验 + 系统级稳定流畅」**。

### 1.2 MenuClear 的差异化价值主张
**MenuClear = 「默认零录屏权限 + 原生 macOS 26 Liquid Glass 质感 + 刘海屏极简稳定流」**。

核心卖点：
1. **默认零录屏权限**：基础折叠 **0 权限**开箱即用；悬浮栏、快捷键搜索、一键清屏仅需**无障碍（Accessibility）**权限，永远不主动弹窗索要录屏权限；同时为 iStat Menus 等动态图表重度用户保留设置项内**可选开启**的实时像素抓取增强。
2. **原生 Liquid Glass 视觉**：深度适配 macOS 26 Tahoe 的 Liquid Glass 材质、镜面高光边与同心圆角，并在 macOS 15 Sequoia 上优雅降级为原生毛玻璃（`NSVisualEffectView`）。
3. **稳定压倒一切**：放弃高风险的跨进程模拟拖拽和私有 WindowServer hack，拥抱 macOS 原生 `⌘ + 拖拽` 分隔符机制与低内存原生 Swift 6 / AppKit 架构，目标常驻内存 **< 35 MB**、空闲 CPU **< 0.2%**。

---

## 2. 目标、非目标与反目标（Goals, Non-Goals, Anti-Goals）

### 2.1 v1.0 核心目标（Goals）
- **G1 零门槛启动**：下载打开即用，不开启任何系统权限也能立即折叠隐藏菜单栏图标。
- **G2 解决刘海屏遮挡**：在 MacBook 刘海屏与小屏场景下，通过菜单栏下方弹出的 Liquid Glass 悬浮栏（Floating Bar）清晰展示并稳定触发隐藏图标，杜绝顶部图标挤撞刘海。
- **G3 极速效率与隐私清屏**：提供全局快捷键模糊搜索（`⌘⇧M`）直达任意菜单栏应用，以及会议/投屏/录屏一键清屏（`⌘⇧P` + 自动场景识别）。
- **G4 商业化就绪架构**：代码层内置清晰的 Free / Pro 功能门禁（`FeatureGate`）与 `LicenseProviding` 协议，v1.0 公测期默认全解锁积累口碑，v1.1 可零重构挂接 Lemon Squeezy / Paddle 收款。

### 2.2 v1.0 明确非目标（Non-Goals）
- **NG1 不上架 Mac App Store**：MAS 沙盒禁止跨进程无障碍交互与修改全局菜单栏间距，强行适配会阉割核心价值。
- **NG2 v1.0 不做设置页「跨进程模拟拖拽网格编排」**：不通过合成 `CGEvent` 劫持鼠标模拟 `⌘ + 拖拽` 移动第三方图标（规避 macOS 26 光标抢占与坐标漂移问题，留待 v1.1 视社区反馈评估实验模式）。
- **NG3 v1.0 不做菜单栏外框涂色/圆角/分段皮肤美化**：视觉美化极易随 macOS 小版本升级失效，且与 macOS 26 Tahoe 原生 Liquid Glass 顶栏设计哲学冲突。
- **NG4 v1.0 不做复杂多条件自动化脚本引擎**（如基于电池百分比/Wi-Fi SSID/AppleScript 编排）：v1.0 聚焦最高频的「会议/录屏一键清屏」场景，保持心智简洁。
- **NG5 v1.0 不直接对接真实支付网关**：首版聚焦产品留存与口碑公测，仅预埋 `LicenseManager` 抽象与本地 Free/Pro 预览开关。

### 2.3 反目标（Anti-Goals — 技术上可行但产品上视为失败的情况）
- **AG1 首次启动即弹出录屏权限请求**：哪怕用户只开了基础版或默认 Pro 功能，只要在未手动开启实验开关的情况下触发了 macOS 录屏授权弹窗，即判定为 P0 违背产品定位缺陷。
- **AG2 图标闪烁、消失找不回或菜单弹到屏幕外**：异常退出、崩溃或切换外接显示器后导致用户系统图标永久丢失不可见，属于不可接受的信任事故。
- **AG3 明显资源占用或掉帧**：空闲状态下持续轮询全屏幕截图或高频遍历无障碍树导致 CPU 飙升、笔记本掉电。

---

## 3. 环境与技术约束（Constraints）

| 约束维度 | 具体要求 |
| :--- | :--- |
| **系统兼容** | 最低部署目标 **macOS 15.0 (Sequoia)**；运行时按 `#available(macOS 26.0, *)` 启用 macOS 26 Tahoe 原生 Liquid Glass API。 |
| **开发环境** | 本机验证环境：macOS 26.6.2 (Build 25G83) + Xcode 27.2；使用 Swift 6（严格并发模式）+ SwiftUI + AppKit。 |
| **权限分级** | **Tier 0**：0 权限；**Tier 1**：仅 `AXIsProcessTrusted`（无障碍）；**Tier 2**（默认关闭）：按需 `ScreenCaptureKit` 单帧截屏权限。 |
| **外置盘构建红线** | 所有 Xcode `DerivedData`、SwiftPM 缓存、Archive 与 DMG 打包中间产物必须定向至外置卷（`/Volumes/SheetMileBuild/MenuClear` 或 `/Volumes/T7 Shield`），严禁写入内置盘。 |
| **签名与分发** | 非沙盒（Hardened Runtime Enabled），正式发版需 Apple Developer ID Application 签名 + `notarytool` 公证 + Sparkle EdDSA 签名。 |
| **国际化语言** | v1.0 原生内置 4 种语言（`Localizable.xcstrings`）：**English (`en`)、简体中文 (`zh-Hans`)、日本語 (`ja`)、한국어 (`ko`)**，布局与搜索全面适配中日韩英四语。 |
| **最小依赖原则** | 仅允许轻量成熟 SwiftPM 依赖：`Sparkle`（自动更新）与 `KeyboardShortcuts`（全局快捷键）；开机自启使用系统原生 `SMAppService.mainApp`。 |

---

## 4. 技术架构方案对比与选型（Approaches）

需求对齐阶段共评估了 3 种核心架构路线：

| 方案 | 权限要求 | 悬浮栏/搜索图标呈现 | 优势 | 劣势 / 权衡 |
| :--- | :--- | :--- | :--- | :--- |
| **方案 A：渐进式双引擎（最终选定）** | 默认 0 权限 / 仅无障碍；高阶可选录屏 | 默认原生 App 图标 + 系统 SF Symbol + 名称；开启增强后支持 `ScreenCaptureKit` 实景单帧 | 兼顾「零录屏隐私卖点」与「iStat 等动态图表用户」需求；新手零阻力上手；macOS 26 极稳定 | 需维护两套图标渲染提供者（`MetadataIconProvider` + `LivePixelIconProvider`），架构略复杂于纯无障碍方案 |
| **方案 B：彻底零录屏** | 永远 0 权限 / 仅无障碍 | 永远仅显示 App 图标 + SF Symbol + 名称 | 隐私承诺绝对纯净，代码体积最小 | 无法满足希望在悬浮栏直接看网速/CPU 微图的极客用户，可能丢失部分核心付费转化 |
| **方案 C：全实景像素引擎** | 启动即强制无障碍 + 录屏 | 1:1 实时截取菜单栏原像素 | 视觉与 Bartender/Thaw 一致 | 违背核心差异化，直面 macOS 定期录屏安全弹窗，且在 macOS 26 架构变动下易崩易闪 |

**选定结论**：采用 **方案 A（渐进式双引擎）**。所有核心路径默认以 Tier 0 + Tier 1 零录屏闭环运行，Tier 2 作为显式 opt-in 高级选项隔离在独立 Service 中。

---

## 5. 系统模块与功能详细设计

### 5.1 功能与商业化边界总表（Free vs Pro）

| 模块 | 功能点 | 层级 | 所需最低权限 | v1.0 公测状态 |
| :--- | :--- | :--- | :--- | :--- |
| 三区折叠引擎 | 常驻 / 隐藏 / 彻底隐藏分区、点击/悬停/滚轮展开、自动收起、指示器样式、开机自启 | **Free** | **Tier 0（0 权限）** | 开放 |
| 引导与排错 | 新手 `⌘+拖拽` 动画引导、崩溃/退出自恢复机制、多显示器自适应 | **Free** | Tier 0 | 开放 |
| 刘海屏悬浮栏 | 菜单栏下方 Liquid Glass 独立二级面板、点击/右键代理触发、自动避让刘海与屏幕边界 | **Pro** | **Tier 1（仅无障碍）** | 公测全开（走 `FeatureGate`） |
| 快捷键搜索 | 全局快捷键（`⌘⇧M`）呼出搜索浮窗、中英文/拼音模糊搜、自定义别名、键盘左右键触发 | **Pro** | **Tier 1（仅无障碍）** | 公测全开 |
| 会议/录屏清屏 | 一键清屏（`⌘⇧P`，独立 `privacySpacer` 连同常驻区第三方敏感图标一并隐藏）、最右清屏保留区、会议/投屏镜像自动侦测与恢复 | **Pro** | Tier 0（手动）/ Tier 1（自动侦测） | 公测全开 |
| 图标间距压缩 | 调整系统 `NSStatusItemSpacing` / `SelectionPadding`、预设档位、一键还原默认 | **Pro** | Tier 0 | 公测全开 |
| 实时像素图标 | 设置内手动开启，打开悬浮栏时按需单帧截取动态监控类图标原像素 | **Pro（实验）** | **Tier 2（可选录屏）** | 默认关闭，手动开启 |

---

### 5.2 模块一：三区折叠引擎（`StatusBarSpacerEngine` — Tier 0）

#### 布局拓扑（菜单栏自左向右）
```text
[应用菜单] ... [彻底隐藏区] [alwaysHiddenSpacer] [隐藏区] [hiddenSpacer] [mainToggleItem] [常驻区] [privacySpacer*] [privacyExitDot*] [控制中心/时钟]
```
*(说明：macOS 菜单栏状态项按自右向左顺序排列，系统通过 `NSStatusItem.autosaveName` 持久化相对位置。带 `*` 号的 `privacySpacer` 与 `privacyExitDot` 在常规模式下长度均为 `0pt` 完全隐形，仅在开启「一键清屏」或整理清屏保留区时生效。)*

#### 状态机设计
1. **`collapsed`（默认收起态）**
   - `hiddenSpacer.length = 10_000`（推走隐藏区及更左侧所有图标）
   - `alwaysHiddenSpacer.length = 10_000`
   - `privacySpacer.length = 0`，`privacyExitDot.length = 0`
   - `mainToggleItem` 显示简洁指示图标（如 `<` / `•` / 自定义 SF Symbol，宽度 `22–26pt`）。
2. **`expandedInline`（行内展开态 — Free 默认、未授予无障碍时的自动降级态，或用户手动指定）**
   - `hiddenSpacer.length = 18`（显示淡色竖线/圆点分隔符）
   - `alwaysHiddenSpacer.length = 10_000`（彻底隐藏区保持隐藏）
   - 若已授予无障碍权限且开启悬浮栏模式（或展开后超出当前屏幕刘海右侧可用宽度），自动使用 `expandedFloating` 悬浮栏避免与刘海撞车；若未授予无障碍权限，则平滑保持 `expandedInline` 行内展开，绝不弹错误阻断。
3. **`expandedFloating`（悬浮栏展开态 — Pro 刘海屏默认，需 Tier 1 无障碍权限）**
   - 顶栏 `hiddenSpacer` 保持 `10_000`（顶栏纹丝不动、零跳动！）
   - 在鼠标所在屏幕（`NSScreen`）弹出 `FloatingBarPanel` 展示隐藏区图标列表。
4. **`reordering`（编辑 / 揭示彻底隐藏区态）**
   - 触发方式：`⌥ + 点击` `mainToggleItem` 或设置页点击「整理图标分区」。
   - `hiddenSpacer` 与 `alwaysHiddenSpacer` 均收缩为清晰带标识的分割胶囊（如 `隐藏 │` 与 `彻底隐藏 ││`），用户按住 `⌘` 直接原生拖拽图标跨分隔符完成分区。
5. **`privacyCleared`（一键清屏态 — Pro）**
   - `privacySpacer.length = 10_000`（瞬间将常驻区第三方敏感图标如 Slack/微信/通知与隐藏区一并推离屏幕！）
   - `privacyExitDot` 展开为 `16pt` 极淡（`15%` 不透明度）微点指示器留在控制中心左侧，供鼠标点击退出（也可按 `⌘⇧P` 随时恢复）；悬停展开与滚轮展开在清屏态下自动锁定防误触。

#### 触发与自动收起机制
- **展开触发**（用户可在设置里独立开关）：
  - 左键点击 `mainToggleItem`（默认开启）
  - 鼠标悬停于 `mainToggleItem` 或菜单栏空白区（可调延迟 `150ms–400ms`，防止路过误触）
  - 鼠标置于顶部菜单栏区域时双指/滚轮上下滑动（通过全局 `NSEvent.addGlobalMonitorForEvents(matching: .scrollWheel)` 监听菜单栏 `y` 坐标范围，**不需要**录屏权限）
- **自动收起**：
  - 失焦点击桌面或其他窗口立即收起
  - 鼠标离开菜单栏/悬浮栏后按可配置延迟收起（默认 `5 秒`，可选 `3s / 5s / 10s / 手动`）
  - 按 `Esc` 立即收起
- **防失联安全机制（解决反目标 AG2）**：
  - `applicationWillTerminate` 中强制重置所有 spacer 宽度为 `0` 并移除 `NSStatusItem`，确保应用退出、更新重启或切换策略时不会残余空白把系统图标锁死在屏幕外。
  - 启动时检测 `autosaveName` 顺序是否错乱（例如用户误把 `alwaysHiddenSpacer` 拖到了 `mainToggleItem` 右边），若检测到倒置自动重置为安全默认顺序并给出一句轻提示。

---

### 5.3 模块二：无障碍发现与代理点击引擎（`AccessibilityCatalogEngine` & `ClickProxyOrchestrator` — Tier 1）

#### 1. 菜单栏项目枚举（零录屏）
- 扫描目标：
  - 所有 `NSWorkspace.shared.runningApplications` 中具备 GUI/Accessory 身份的进程
  - 系统核心进程：`ControlCenter`、`SystemUIServer`（及 macOS 26 新增菜单栏宿主进程，将在 Day-1 Spike 实测确认）
- 提取模型 `MenuBarItemDescriptor`：
  ```swift
  struct MenuBarItemDescriptor: Identifiable, Hashable {
      let id: String                  // 稳定复合键：bundleID + axIdentifier/title + index
      let pid: pid_t
      let bundleIdentifier: String?
      let appName: String             // 本地化应用名
      let itemTitle: String?          // AXTitle / AXDescription / AXHelp 清洗值
      let axIdentifier: String?       // 系统项识别关键（如 BentoBox / WiFi / Battery）
      let frame: CGRect               // AXPosition + AXSize
      let zone: MenuBarZone           // .visible / .hidden / .alwaysHidden / .unknown
      let isSystemItem: Bool
      let customAlias: String?        // 用户在设置中配置的搜索别名
  }
  ```
- **智能图标解析（零录屏也能高颜值）**：
  - 第三方应用：读取 `NSRunningApplication(processIdentifier: pid)?.icon`（高分 App 图标），并按规则做统一的圆角微缩裁剪，避免杂乱。
  - 系统控制中心项：内置 `SystemItemSymbolMapper`（匹配 Wi-Fi、蓝牙、电池、声音、专注模式、隔空投送、屏幕镜像、输入法、时间机器、VPN、聚光灯等），渲染原生 **SF Symbols** 单色模板图标。
- **分区判定逻辑与缓存**：
  - 由于收起态下被推走的图标 `frame.origin.x` 可能落在屏幕左侧负坐标或被系统裁剪，引擎在每次 `expandedInline` / `reordering` 或打开设置清单时刷新并持久化「最近一次已知分区快照」，收起态下直接结合当前 `x < hiddenSpacer.x` 与快照判定分区，保证列表准确不漂移。
- **低功耗刷新策略（解决反目标 AG3）**：
  - **绝不**用高频定时器每秒轮询无障碍树！
  - 仅在以下事件按需刷新：打开悬浮栏前、呼出搜索面板前、打开设置图标清单时、`NSWorkspace.didLaunchApplicationNotification` / `didTerminateApplicationNotification` 防抖后（`500ms`）。

#### 2. 点击与右键代理触发（`ClickProxyOrchestrator`）
当用户在「悬浮栏」或「搜索面板」点击（或右键）一个处于隐藏区的图标时：
1. 若目标当前已在主屏可见菜单栏安全区内（避开刘海与左侧应用菜单）：直接执行 `AXPress`（右键则执行 `AXShowMenu` 或合成右键 `CGEvent`）。
2. 若目标当前被 spacer 推离屏幕（隐藏态）：
   - **临时拉回触发流（Smart Ephemeral Reveal）**：
     1. 关闭悬浮栏/搜索面板；
     2. 临时将 `hiddenSpacer`（若属于彻底隐藏区则含 `alwaysHiddenSpacer`）收缩到 `0`；
     3. 等待 `1–2` 帧（约 `30–60ms`）重读目标 `AXPosition`，确认其进入可见屏幕区间；
     4. 优先尝试 `AXPress`；若目标不支持 `AXPress` 或为右键操作，记录当前光标位置 → 合成瞬时 `CGEvent` 左键/右键点击目标中心 → 立即将光标归位；
     5. 监听全局点击/应用失焦/菜单关闭事件（或短暂窗口期），待用户关闭该图标弹出的原生菜单/Popover 后自动恢复 spacer 收起状态。
   - *(注：若目标图标数量过多导致收缩后仍被刘海遮挡，Day-1 Spike 将重点验证 macOS 26 下的回退策略，如提示调整常驻区数量或切换临时聚焦。)*

---

### 5.4 模块三：刘海屏 Liquid Glass 悬浮栏（`FloatingBarPanelController` — Pro）

- **窗口类型**：无标题栏 `NSPanel`（`styleMask: [.borderless, .nonactivatingPanel]`，`level: .statusBar`，`collectionBehavior: [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]`），点击时不抢占当前工作窗口焦点。
- **多屏与刘海感知定位**：
  - 始终在**当前鼠标所在屏幕**（键盘呼出搜索时为当前活跃屏幕）创建并定位面板，按*该独立屏幕*的 `safeAreaInsets.top` 与 `auxiliaryTopLeftArea` / `auxiliaryTopRightArea` 动态判定是否有刘海（MacBook 内置屏启用刘海避让，外接 4K 显示器自动贴合常规顶栏无多余留白）。
  - 默认锚定在 `mainToggleItem` 正下方 `6pt` 处（自动向右/向左贴边防溢出屏幕）；在刘海屏上可选「刘海正下方居中弹出」模式，视觉高度对称。
- **双代视觉材质**：
  - **macOS 26 Tahoe**：使用 SwiftUI 原生 Liquid Glass 胶囊容器（`.glassEffect(.regular, in: .capsule / .rect(cornerRadius: 16))`）、物理折射边缘高光、丝滑弹簧展开动效（`spring(response: 0.24, dampingFraction: 0.82)`）。
  - **macOS 15 Sequoia**：使用 `.ultraThinMaterial` + `0.5pt` 半透明高光描边 + 轻柔投影，保持同等精致感。
- **交互细节**：
  - 展示隐藏区所有图标（支持单行横向紧凑排布，溢出时自动折为 2 行网格，彻底解决超多图标装不下的问题）。
  - Hover 任意图标显示轻量 Tooltip（应用名 + 图标描述，支持展示实时副标题如电池/状态文本）。
  - 左键点击触发主菜单，右键（或 `⌃+点击`）触发右键菜单。
  - 右侧固定提供 2 个极简快捷动作按钮：**一键清屏开关**、**打开设置/搜索**。

---

### 5.5 模块四：全局快捷键搜索面板（`CommandPaletteController` — Pro）

- **默认快捷键**：`⌘⇧M`（用户可在设置中自由修改或清除）。
- **核心能力**：
  - 居中偏上浮现轻量 Liquid Glass 搜索条（宽 `480pt`），打开瞬间自动聚焦输入框，刷新最新菜单栏项目清单。
  - **多语言模糊匹配引擎（零外部依赖）**：同时匹配 `appName`、`itemTitle`、英文首字母缩写、用户自定义别名，并原生支持中日韩检索：
    - 中文（`zh-Hans`）：基于 `CFStringTransform` 转拼音全拼与首字母；
    - 日语（`ja`）：平假名/片假名互认（`kCFStringTransformHiraganaKatakana`）、全角半角归一与罗马音检索；
    - 韩语（`ko`）：原生 Unicode 拆解支持韩文初声（초성，如输入 `ㅋㅌ` 匹配 `카카오톡`）检索。
  - **键盘全流程**：`↑`/`↓` 切换选中项、`↵` 触发左键、`⇧↵` 触发右键、`Esc` 关闭。
  - 空输入态优先显示「最近使用 3 项 + 全部隐藏项」，单手即可高频触发。

---

### 5.6 模块五：会议 / 录屏一键清屏模式（`PrivacyClearController` — Pro）

- **手动触发**：全局快捷键 `⌘⇧P`、悬浮栏快捷按钮或右键菜单「清屏模式」。
- **清屏行为（基于独立最右 `privacySpacer` 的真清屏机制）**：
  - 触发后，`privacySpacer.length` 瞬间展开至 `10_000`，将**常规常驻区（如微信、Slack、Telegram、VPN 等敏感图标）与隐藏区图标一次性全部推离屏幕**，顶栏仅保留位于 `privacySpacer` 右侧的**清屏保留区**（默认仅保留系统控制中心、时钟，以及用户 `⌘ + 拖拽` 到最右侧保留的电池/Wi-Fi）和 1 个极淡（`15%` 不透明度）的退出微点 `privacyExitDot`。
  - 清屏态下自动锁定悬停/滚轮展开，防止录屏演示期间鼠标滑过顶部意外弹出私密图标；再次按 `⌘⇧P`、点击退出微点或会议/投屏结束时瞬间恢复原状。
  - **零权限可用 + 0 闪烁 + 100% 可逆**：不涉及跨进程重排第三方图标，退出应用时强制归零，绝不造成图标残留消失。
- **自动侦测触发（可选开关，默认关闭或引导开启，零录屏权限）**：
  - **屏幕镜像 / 外接投屏侦测**：监听 `CGDisplayRegisterReconfigurationCallback`，检测 `CGDisplayIsInMirrorSet` 触发自动清屏，断开镜像自动恢复。
  - **常见会议与录屏应用侦测**：监听 `NSWorkspace` 进程启停与前台切换，支持用户勾选自动触发白名单应用（内置常见预设：Zoom、Microsoft Teams、FaceTime、OBS Studio、Loom、Screen Studio、CleanShot X、QuickTime Player）。

---

### 5.7 模块六：菜单栏图标间距压缩（`SpacingPreferencesService` — Pro）

- **底层机制**：读写当前用户 `NSGlobalDomain` 下的 macOS 原生键值：
  - `NSStatusItemSpacing`
  - `NSStatusItemSelectionPadding`
- **预设档位**：
  - **系统默认**（删除这两个自定义 key，100% 还原原厂状态）
  - **舒适紧凑**（`spacing: 10`, `padding: 6`）
  - **紧密（推荐刘海屏）**（`spacing: 6`, `padding: 4`）
  - **极致紧凑**（`spacing: 2`, `padding: 2`）
- **体验与安全护栏**：
  - 变更后明确提示：「已写入系统偏好。系统自带图标将自动刷新；部分已运行的第三方应用需重新启动对应应用或重新登录后完全生效。」
  - 提供安全的「刷新系统栏」按钮（温和重启 `ControlCenter` / `SystemUIServer` 前弹出一次确认，避免打断正在进行的录屏/投屏）与显著的「一键恢复默认」按钮。

---

### 5.8 模块七：可选实景像素图标增强（`OptionalLiveIconCaptureService` — Tier 2，默认关闭）

- **默认状态**：**完全关闭**，冷启动及日常运行不初始化任何 `ScreenCaptureKit` 对象。
- **开启流程**：
  1. 用户主动进入「设置 → 高级 → 实时像素图标」点击开关；
  2. 弹出清晰的透明隐私说明卡（明确告知仅在打开悬浮栏瞬间按需抓取菜单栏区域单帧，不录制视频、不联网上传、随时可关）；
  3. 用户确认后才调用 `CGRequestScreenCaptureAccess()`。
- **执行机制**：
  - 使用 macOS 15+ 原生 `SCScreenshotManager.captureImage(contentFilter:configuration:)` 对菜单栏窗口区域执行单帧快照，按 `AXFrame` 精确裁剪对应图标并做短时内存缓存（`2s` 节流）。
  - 权限被撤销或截图失败时静默降级回 Tier 1（App 图标 + SF Symbol），零崩溃、零弹窗骚扰。

---

### 5.9 模块八：Freemium 商业化预埋（`LicenseManager` & `FeatureGate`）

- **协议抽象**：
  ```swift
  enum ProFeature: String, CaseIterable {
      case floatingBar
      case commandPalette
      case privacyClear
      case spacingCompression
      case livePixelIcons
  }

  protocol LicenseProviding: Sendable {
      var status: LicenseStatus { get }
      func isUnlocked(_ feature: ProFeature) -> Bool
      func activate(key: String) async throws
      func deactivate() async throws
  }
  ```
- **v1.0 实现**：默认注入 `PublicBetaLicenseProvider`（全部 `ProFeature` 解锁，设置页底部展示优雅的「v1.0 公测版 · 全部 Pro 能力限时免费体验」提示条），并在 DEBUG 构建中提供 Free/Pro 模拟切换开关用于验收免费版与付费墙 UI。
- **v1.1 演进路径**：直接替换为 `LemonSqueezyLicenseProvider`（支持 14 天试用 + 激活码验证 + 本地签名离线宽限期），无需修改业务视图代码。

---

### 5.10 引导体验、设置中心与数据持久化

1. **首次启动 3 步轻引导（Onboarding）**：
   - 第 1 步（欢迎与 0 权限立即可用）：展示简洁动画演示 `⌘ + 拖拽` 把图标拖过 MenuClear 分隔符即可隐藏，用户当下即可动手试一次。
   - 第 2 步（可选开启无障碍权限）：用大白话说明「仅用于开启刘海屏悬浮栏、快捷键搜索与一键清屏；**绝不申请录屏权限**」，提供一键跳转系统设置与「先跳过，只用基础折叠」按钮。
   - 第 3 步（完成）：告知默认快捷键（`⌘⇧M` 搜索、`⌘⇧P` 清屏）并自动常驻菜单栏。
2. **设置中心（原生 macOS Settings Window，左侧边栏 5 个清晰分类）**：
   - **通用（General）**：开机自启、指示器图标样式、展开触发方式（点击/悬停/滚轮）、自动收起延迟、Sparkle 检查更新。
   - **悬浮栏与搜索（Bar & Search）**：行内展开 vs Liquid Glass 悬浮栏偏好、弹出位置（跟随图标 / 刘海居中）、快捷键配置、已识别图标清单（查看分区、测试触发、配置搜索别名）。
   - **隐私清屏（Privacy）**：清屏快捷键、自动侦测投屏/会议应用开关与清单、视觉淡化设置。
   - **外观与间距（Spacing）**：图标间距预设（默认/舒适/紧密/极致）+ 一键还原默认。
   - **高级与隐私（Advanced & License）**：权限状态体检仪表盘（一目了然显示无障碍/录屏当前状态）、实时像素图标实验开关、许可证状态（Public Beta 标识）、重置分区/导出诊断日志。
3. **持久化**：使用 `UserDefaults`（常规偏好与快捷开关）+ `~/Library/Application Support/MenuClear/config.json`（图标别名、自定义规则、自动清屏应用列表），结构版本化（`schemaVersion: 1`），支持干净导出/重置。

---

## 6. 视觉设计与交互原型门禁（Design System & HTML Prototype Gate）

### 6.1 视觉原则（已于原型评审定稿）
- **品牌标识（已于实机+原型双验收定稿）**：
  - **App Logo**：**3 · 冰川清拢（Glacial Cascade）**——清透冰蓝玻璃方圆底座，叠层磨砂玻璃片自左向右轻盈滑入冰川蓝青主玻璃面，搭配锐利白色折叠箭头，如 Apple 原生 macOS 26 组件般通透清净。
  - **点睛色体系**：**清透冰川蓝青（Glacial Cyan-Blue）**——主色浅色 `#0284C7` / 深色 `#12A8E8`，侧栏活跃态与开关采用 `#0E9BF0 → #06B6D4` 冰川青蓝微渐变，深浅模式均冷静清透，普通操作按钮保持原生中性色杜绝警告感。
- **极致克制、原生融合**：像工业级硬件厂商打造的原生 macOS 系统组件，不喧宾夺主。
- **双代自适应材质**：macOS 26 Tahoe 优先原生 Liquid Glass 折射容器与同心圆角；macOS 15 Sequoia 采用 `.ultraThinMaterial` + 精致 0.5pt 镜面高光边框。
- **深浅模式双适配**：严格使用系统语义色与双模式高对比度 Token，杜绝硬编码纯黑/纯白。
- **图标标准**：全应用采用 SF Symbols（专业光学对齐矢量图标），绝不使用粗糙手绘图形或系统 Emoji 充当 UI 图标。

- **多语言防截断与排版规范（EN / 简中 / 日語 / 한국어）**：侧边栏宽度与按钮采用自适应弹性布局（设置侧边栏最小宽度 `≥ 190pt`），日语/韩语较长文案绝不硬截断或重叠；悬浮栏 Tooltip 自动适配行宽。

### 6.2 强制前置原型门禁（用户已确认）
在编写任何 SwiftUI 业务界面代码之前，必须先产出**单文件零依赖的可交互 HTML 原型**（支持浅色/深色模式、macOS 26 Liquid Glass / macOS 15 材质切换，以及 **EN / 简中 / 日本語 / 한국어 四语实时切换**），在浏览器中交互式模拟并评审以下 4 个核心画面：
1. **桌面顶栏模拟区（含 MacBook 刘海）**：可点击/悬停/滚轮体验三区收起、行内展开、`⌘+拖拽` 编辑态与一键清屏态；
2. **Liquid Glass 悬浮展开栏**：多图标排列、Hover 提示、点击模拟触发与快捷动作按钮；
3. **快捷键搜索面板（`⌘⇧M`）**：真实可输入过滤、键盘上下选择与回车反馈；
4. **原生风格设置中心**：5 个侧边栏分组与权限隐私看板。

---

## 7. 关键技术风险与 Day-1 验证 Spike

由于 macOS 26 Tahoe（本机 `26.6.2`）对菜单栏底层窗口机制做出了重要调整，在进入全面研发前，必须先执行一个 **极速技术验证 Spike（只验证核心系统边界，不做 UI 精修）**，用物理运行结果确认以下 4 个关键点：

| 验证项 | 验证目标 | 通过标准 | 失败回退预案 |
| :--- | :--- | :--- | :--- |
| **S1 `NSStatusItem` 推挤稳定性** | 在 macOS 26.6.2 + 刘海/外接屏环境下，动态改变 `hiddenSpacer` 与 `alwaysHiddenSpacer` 长度至 `10_000` 并恢复 | 左侧图标稳定隐藏且恢复无残留、无闪烁、重启后顺序保持 | 改用屏幕精确宽度分步伸缩或双状态项长度补偿策略 |
| **S2 `AXExtrasMenuBar` 全量发现** | 仅授予无障碍权限（**无录屏权限**），扫描第三方 App + `ControlCenter` + `SystemUIServer` 菜单栏项 | 能获取 90%+ 常见第三方与系统菜单栏项的 PID、名称/标识与坐标 | 补充遍历 macOS 26 新增菜单栏宿主进程（实测抓包确认进程名） |
| **S3 隐藏项 Click-Proxy 触发** | 处于收起态时，通过「临时收缩 spacer → `AXPress`/合成点击 → 弹出菜单 → 自动收起」触发至少 3 类典型 App（系统 Wi-Fi、原生 AppKit 菜单、SwiftUI `MenuBarExtra`） | 下拉菜单或 Popover 准确弹在屏幕可见区，关闭后自动优雅收起 | 区分菜单类 vs Popover 类采用差异化延时与聚焦恢复策略 |
| **S4 `SCScreenshotManager` 按需单帧** | 验证在未开启该开关时，进程冷启动与常规运行**绝不**触发任何录屏权限弹窗；手动开启后能正常抓取菜单栏单帧 | 开关关闭态 TCC 零录屏记录；开启态单帧耗时 `< 80ms` | 将 Tier 2 降级为实验隐藏项或延后至 v1.1 |

---

## 8. 决策归属清单（用户确认 vs 架构师提案）

### 8.1 用户已明确拍板
- 产品定位：面向大众的精品独立产品（`MenuClear`），非沙盒独立分发（DMG / Homebrew / Sparkle）。
- 差异化方向：零录屏权限 / 极简稳定流 + macOS 26 原生 Liquid Glass + 刘海屏体验。
- 架构选型：方案 A（渐进式双引擎：基础 0 权限 + 默认无障碍 + 可选录屏实景增强）。
- 商业模式与 MVP 范围：Freemium 精锐 MVP（Free 三区折叠；Pro 悬浮栏 + 快捷键搜索 + 会议/录屏清屏 + 间距压缩）；v1.0 预留 `LicenseManager` 接口先公测，v1.1 挂收款。
- 分区交互：原生 `⌘ + 拖拽` 跨分隔符 + 设置页清单管理与动效引导。
- 系统门槛：macOS 15 Sequoia 起步，macOS 26 Tahoe 自动启用 Liquid Glass。
- 语言适配：原生支持四语（English / 简体中文 / 日本語 / 한국어）。
- 研发节奏：需求定稿 → 交互式 HTML 视觉原型评审 → Swift/SwiftUI 原生实现。

### 8.2 本文档中由我提出的工程默认决策（请审阅，如有异议可直接推翻）
1. **真·一键清屏实现机制**：在控制中心左侧预埋常规 `0pt` 隐形的 `privacySpacer` + `privacyExitDot`，开启清屏时一键把**常驻区第三方敏感图标与隐藏区图标全部推离屏幕**，仅保留最右侧系统栏与清屏保留区，并锁定防悬停误展开（0 闪烁、零重排风险、100% 可逆）。
2. **四语国际化基建与排版保护**：v1.0 即采用 Xcode 原生 `Localizable.xcstrings` 内置 **English (`en`) + 简体中文 (`zh-Hans`) + 日本語 (`ja`) + 한국어 (`ko`)**，并在交互式 HTML 原型阶段就提供四语实时切换验收，提前消灭日韩长文案溢出/截断隐患。
3. **无障碍未授权平滑降级**：用户跳过无障碍权限时，基础点击/悬停/滚轮始终平滑运行于 Tier 0 行内展开模式，绝不弹阻断提示；仅当主动点击悬浮栏或呼出搜索时弹出温和的无障碍说明卡。
4. **默认快捷键**：搜索面板 `⌘⇧M`，一键清屏 `⌘⇧P`（用户均可在设置内自由重绑）。
5. **自动清屏侦测策略**：默认关闭，用户在设置中勾选开启；仅使用无录屏权限的屏幕镜像事件（`CGDisplayIsInMirrorSet`）与会议/录屏进程监听。
6. **中日韩英原生模糊搜**：使用系统原生 `CFStringTransform` + Unicode 韩文初声（초성）拆解，实现零依赖的英文缩写、中文拼音/首字母、日语假名/罗马音及韩语初声模糊检索。
7. **最小外部依赖**：SwiftPM 仅引入 `Sparkle` 与 `KeyboardShortcuts`，其余全部原生实现以将内存严控在 `35 MB` 以内。
8. **前置 Day-1 Tahoe 技术 Spike**：在全面铺开 Swift 代码前，优先在本机 macOS 26.6.2 实测 S1–S4 四项系统边界，消除底层不确定性。
