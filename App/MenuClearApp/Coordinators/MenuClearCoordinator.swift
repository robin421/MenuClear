import AppKit
import Foundation
import MenuClearCore
import Observation

@MainActor
@Observable
final class MenuClearCoordinator {
    // Core state
    var config: AppConfig
    var expansionState: BarExpansionState = .collapsed
    var discoveredItems: [MenuBarItemDescriptor] = []
    var draftItems: [MenuBarItemDescriptor] = []
    var livePixelIcons: [String: NSImage] = [:]
    var hasAccessibilityPermission: Bool = false
    var hasScreenRecordingPermission: Bool = false
    var previewFreeTier: Bool = false
    var isSyncingLayout: Bool = false
    var layoutSyncCompleted: Int = 0
    var layoutSyncTotal: Int = 0
    var statusBannerMessage: String?
    var lastUpdateResult: UpdateCheckResult?

    var pendingChangedItemIDs: Set<String> {
        LayoutOrderingEngine.changedItemIDs(baseline: discoveredItems, draft: draftItems)
    }

    var hasPendingLayoutChanges: Bool {
        !pendingChangedItemIDs.isEmpty
    }

    // Engines & Services
    private var stateMachine: StatusBarStateMachine
    private var lastHoverExpandDate: Date = .distantPast
    private var lastOutsideCollapseDate: Date = .distantPast
    private let hoverClickGuardSeconds: TimeInterval = 0.70
    private var permissionWatcherTask: Task<Void, Never>?
    private var accessibilityDistributedObserver: NSObjectProtocol?
    private var catalogScanTask: Task<Void, Never>?
    private var lastCatalogScanDate: Date = .distantPast
    private let configStore: AppConfigStore
    let spacerEngine: StatusBarSpacerEngine
    let triggerMonitor: TriggerMonitor
    let catalogEngine: AccessibilityCatalogEngine
    let clickProxy: ClickProxyOrchestrator
    let dragReorderEngine: MenuBarDragReorderEngine
    let spacingService: SpacingPreferencesService
    let loginItemService: LoginItemService
    let hotKeyService: GlobalHotKeyService
    let privacyAutoDetector: PrivacyAutoDetector
    let updateChecker: any UpdateChecking
    let fuzzyMatcher = FuzzySearchMatcher()

    // UI Callbacks (wired by AppDelegate / Panel Controllers in Task 7)
    var onShowFloatingBar: (() -> Void)?
    var onUpdateFloatingBar: (() -> Void)?
    var onHideFloatingBar: (() -> Void)?
    var onToggleCommandPalette: (() -> Void)?
    var onOpenSettings: (() -> Void)?
    var onOpenOnboarding: (() -> Void)?
    var onShowContextMenu: ((NSView) -> Void)?
    var onRequestLiveIconsCapture: (@MainActor ([MenuBarItemDescriptor], CGDirectDisplayID, CGRect) async -> [String: NSImage])?

    var featureGate: FeatureGate {
        previewFreeTier
            ? FeatureGate(provider: PreviewFreeLicenseProvider())
            : FeatureGate(provider: PublicBetaLicenseProvider())
    }

    init(
        configStore: AppConfigStore = AppConfigStore(),
        spacerEngine: StatusBarSpacerEngine = StatusBarSpacerEngine(),
        triggerMonitor: TriggerMonitor = TriggerMonitor(),
        catalogEngine: AccessibilityCatalogEngine = AccessibilityCatalogEngine(),
        spacingService: SpacingPreferencesService = SpacingPreferencesService(),
        loginItemService: LoginItemService = LoginItemService(),
        hotKeyService: GlobalHotKeyService = GlobalHotKeyService(),
        privacyAutoDetector: PrivacyAutoDetector = PrivacyAutoDetector(),
        updateChecker: any UpdateChecking = AppcastUpdateChecker()
    ) {
        self.configStore = configStore
        self.spacerEngine = spacerEngine
        self.triggerMonitor = triggerMonitor
        self.catalogEngine = catalogEngine
        self.clickProxy = ClickProxyOrchestrator(catalog: catalogEngine)
        self.dragReorderEngine = MenuBarDragReorderEngine(catalog: catalogEngine)
        self.spacingService = spacingService
        self.loginItemService = loginItemService
        self.hotKeyService = hotKeyService
        self.privacyAutoDetector = privacyAutoDetector
        self.updateChecker = updateChecker

        let maxW = NSScreen.screens.map(\.frame.width).max() ?? 1512
        self.stateMachine = StatusBarStateMachine(maxDisplayWidth: maxW)

        switch configStore.load() {
        case let .loaded(loaded):
            var migrated = loaded
            // One-time quiet migration from early beta.1 flickery hover/scroll defaults -> rock-steady fixed-button mode
            if migrated.hoverExpandEnabled && migrated.hoverDelayMilliseconds == 220 {
                migrated.hoverExpandEnabled = false
                migrated.scrollExpandEnabled = false
                migrated.autoCollapseSeconds = 0
                migrated.hoverDelayMilliseconds = 350
                try? configStore.save(migrated)
            }
            self.config = migrated
        case let .createdDefault(fresh):
            self.config = fresh
        case let .recoveredDefault(recovered, backupURL):
            self.config = recovered
            self.statusBannerMessage = "Recovered default settings (backup saved at \(backupURL.lastPathComponent))"
        }
        self.config.spacingPreset = spacingService.currentPreset()
        self.config.launchAtLogin = loginItemService.isEnabled
    }

    func start() {
        refreshPermissionFlags()
        catalogEngine.seedZoneCache(config.lastKnownZones)
        catalogEngine.onCatalogInvalidated = { [weak self] in
            self?.refreshCatalog()
        }
        catalogEngine.startObservingWorkspace()

        spacerEngine.installIfNeeded(placement: config.dividerPlacement)
        spacerEngine.setIndicatorStyle(config.indicatorStyle)
        spacerEngine.onMainLeftClick = { [weak self] in self?.toggleBar() }
        spacerEngine.onMainOptionClick = { [weak self] in self?.toggleReordering() }
        spacerEngine.onMainRightClick = { [weak self] view in self?.onShowContextMenu?(view) }
        spacerEngine.onPrivacyExitClick = { [weak self] in self?.togglePrivacyClear() }

        applyCurrentState()
        validateOrderAfterLaunch()

        triggerMonitor.anchorFrameProvider = { [weak self] in self?.spacerEngine.mainToggleFrame() }
        triggerMonitor.isExpandedProvider = { [weak self] in
            guard let s = self?.expansionState else { return false }
            return s == .expandedInline || s == .expandedFloating
        }
        triggerMonitor.onTriggerExpand = { [weak self] in self?.handleHoverOrScrollExpand() }
        triggerMonitor.onTriggerCollapse = { [weak self] in self?.collapseBar() }
        triggerMonitor.onOutsideClick = { [weak self] in self?.collapseBarFromOutside() }
        syncTriggerConfiguration()
        triggerMonitor.start()

        hotKeyService.register(action: .commandPalette, shortcut: .defaultSearch) { [weak self] in
            self?.openCommandPalette()
        }
        hotKeyService.register(action: .privacyClear, shortcut: .defaultPrivacy) { [weak self] in
            self?.togglePrivacyClear()
        }

        privacyAutoDetector.onAutoPrivacyChanged = { [weak self] shouldClear in
            self?.setPrivacyClear(shouldClear)
        }
        syncPrivacyAutoDetector()

        NotificationCenter.default.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshCatalog(force: false)
            }
        }

        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let maxW = NSScreen.screens.map(\.frame.width).max() ?? 1512
                let result = self.stateMachine.transition(.displayWidthChanged(maxW))
                self.applyTransitionResult(result)
            }
        }

        accessibilityDistributedObserver = DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("com.apple.accessibility.api"),
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(180))
                self?.handlePermissionStateCheck()
            }
        }

        refreshCatalog()
        ensurePermissionWatcherIfNeeded()
        if !config.hasCompletedOnboarding {
            onOpenOnboarding?()
        }
    }

    func shutdownForTermination() {
        permissionWatcherTask?.cancel()
        permissionWatcherTask = nil
        catalogScanTask?.cancel()
        catalogScanTask = nil
        if let obs = accessibilityDistributedObserver {
            DistributedNotificationCenter.default().removeObserver(obs)
            accessibilityDistributedObserver = nil
        }
        triggerMonitor.stop()
        catalogEngine.stopObservingWorkspace()
        privacyAutoDetector.stop()
        hotKeyService.unregisterAll()
        let result = stateMachine.transition(.applicationWillTerminate)
        spacerEngine.apply(result.layout, state: .collapsed)
        spacerEngine.resetAllForTermination()
    }

    func refreshPermissionFlags() {
        let wasTrusted = hasAccessibilityPermission
        let nowTrusted = catalogEngine.isTrusted
        hasAccessibilityPermission = nowTrusted
        if nowTrusted {
            permissionWatcherTask?.cancel()
            permissionWatcherTask = nil
        } else {
            ensurePermissionWatcherIfNeeded()
        }
        if !wasTrusted && nowTrusted && expansionState == .expandedFloating {
            onShowFloatingBar?()
        }
    }

    func requestAccessibilityAccess() {
        catalogEngine.requestPermissionPrompt()
        catalogEngine.openAccessibilitySettings()
        ensurePermissionWatcherIfNeeded()
    }

    func resetStaleAccessibilityAndReauthorize() {
        Task { @MainActor [weak self] in
            guard let self else { return }
            _ = await self.catalogEngine.resetOwnStalePermissionRecord()
            try? await Task.sleep(for: .milliseconds(250))
            self.refreshPermissionFlags()
            self.requestAccessibilityAccess()
        }
    }

    private func handlePermissionStateCheck() {
        let wasTrusted = hasAccessibilityPermission
        let nowTrusted = catalogEngine.isTrusted
        guard wasTrusted != nowTrusted else { return }
        hasAccessibilityPermission = nowTrusted
        if nowTrusted {
            permissionWatcherTask?.cancel()
            permissionWatcherTask = nil
            refreshCatalog()
            if expansionState == .expandedFloating {
                onShowFloatingBar?()
            }
        } else {
            discoveredItems = []
            draftItems = []
            ensurePermissionWatcherIfNeeded()
        }
    }

    private func ensurePermissionWatcherIfNeeded() {
        guard !hasAccessibilityPermission, permissionWatcherTask == nil else { return }
        permissionWatcherTask = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                guard !Task.isCancelled, let self else { break }
                if self.catalogEngine.isTrusted {
                    self.hasAccessibilityPermission = true
                    self.permissionWatcherTask = nil
                    self.refreshCatalog()
                    if self.expansionState == .expandedFloating {
                        self.onShowFloatingBar?()
                    }
                    break
                }
            }
        }
    }

    /// Triggers a non-blocking off-main-thread AX scan so clicking `⊞` or activating Settings NEVER stalls the UI.
    func refreshCatalog(force: Bool = true) {
        refreshPermissionFlags()
        guard hasAccessibilityPermission else {
            discoveredItems = []
            draftItems = []
            return
        }
        guard !isSyncingLayout else { return }

        if !force {
            if catalogScanTask != nil { return }
            if !discoveredItems.isEmpty && Date().timeIntervalSince(lastCatalogScanDate) < 3.5 {
                return
            }
        }

        catalogScanTask?.cancel()
        let spacers = spacerEngine.currentSpacerXPositions()
        let aliases = config.customAliases
        let isCollapsed = expansionState == .collapsed || expansionState == .expandedFloating

        catalogScanTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let scanned = await self.catalogEngine.scanMenuBarItemsAsync(
                spacers: spacers,
                aliases: aliases,
                isCollapsed: isCollapsed
            )
            guard !Task.isCancelled else { return }
            self.catalogScanTask = nil
            self.lastCatalogScanDate = Date()
            guard !self.isSyncingLayout else { return }

            let hadUnsavedDraft = self.hasPendingLayoutChanges
            let previousHiddenIDs = self.discoveredItems.filter { $0.zone == .hidden }.map(\.id)
            let ordered = LayoutOrderingEngine.applyCustomOrder(
                items: scanned,
                savedOrder: self.config.customItemOrder
            )
            self.discoveredItems = ordered
            if hadUnsavedDraft {
                self.draftItems = LayoutOrderingEngine.mergeFreshScan(fresh: ordered, intoDraft: self.draftItems)
            } else {
                self.draftItems = ordered
            }

            let updatedCache = self.catalogEngine.currentZoneCache()
            if updatedCache != self.config.lastKnownZones {
                self.config.lastKnownZones = updatedCache
                self.saveConfig()
            }

            let newHiddenIDs = ordered.filter { $0.zone == .hidden }.map(\.id)
            if self.expansionState == .expandedFloating && newHiddenIDs != previousHiddenIDs {
                self.onUpdateFloatingBar?()
            }
        }
    }

    // MARK: - User Actions

    func toggleBar() {
        refreshPermissionFlags()
        // Prevent outside-click-dismiss + immediate status-button bounce re-opening
        if expansionState == .collapsed,
           Date().timeIntervalSince(lastOutsideCollapseDate) < 0.22 {
            return
        }
        // Prevent hover-then-click self-cancellation
        if (expansionState == .expandedFloating || expansionState == .expandedInline),
           Date().timeIntervalSince(lastHoverExpandDate) < hoverClickGuardSeconds {
            triggerMonitor.scheduleAutoCollapseIfNeeded()
            return
        }
        // Zero-flicker fixed-button guarantee: in Floating Drawer mode, NEVER silently fall back
        // to jittery inline top-bar expansion when Accessibility isn't granted yet — open the calm
        // Floating Drawer showing a 1-click Accessibility grant card instead!
        let allowFloating = config.expandMode == .floating && featureGate.isUnlocked(.floatingBar)
        let result = stateMachine.transition(.toggleRequested(
            preferFloating: allowFloating,
            isFloatingUnlocked: featureGate.isUnlocked(.floatingBar),
            hasAccessibility: allowFloating ? true : hasAccessibilityPermission
        ))
        applyTransitionResult(result)
    }

    /// Stages a drag-and-drop move purely in local draft memory (zero lag / zero cursor hijacking).
    /// Changes only apply to the real macOS top menu bar when the user explicitly clicks "Apply Changes".
    func stageMoveItemInDraft(itemID: String, toZone: MenuBarZone, beforeItemID: String?) {
        guard !isSyncingLayout else { return }
        guard let item = draftItems.first(where: { $0.id == itemID }) else { return }
        guard !LayoutOrderingEngine.isSystemPinned(item) else { return }

        draftItems = LayoutOrderingEngine.move(
            itemID: itemID,
            toZone: toZone,
            beforeItemID: beforeItemID,
            in: draftItems
        )
    }

    func discardLayoutDraft() {
        guard !isSyncingLayout else { return }
        draftItems = discoveredItems
    }

    /// Commits all staged drag-and-drop edits in one smooth minimal batch.
    func commitLayoutDraft() {
        guard !isSyncingLayout, hasPendingLayoutChanges else { return }
        let baseline = discoveredItems
        let targetDraft = draftItems
        let plan = LayoutOrderingEngine.computeSyncPlan(baseline: baseline, draft: targetDraft)

        // Persist user sort order & zone intent immediately so Drawer reflects changes right away
        config.customItemOrder = targetDraft.map(\.id)
        for item in targetDraft {
            config.lastKnownZones[item.id] = item.zone
        }
        catalogEngine.seedZoneCache(config.lastKnownZones)
        saveConfig()
        discoveredItems = targetDraft

        guard hasAccessibilityPermission, !plan.isEmpty else {
            // Pure in-drawer reorder needs zero macOS ⌘+Drag — instant zero-stutter commit!
            if expansionState == .expandedFloating {
                onShowFloatingBar?()
            }
            return
        }

        let itemsByID = Dictionary(uniqueKeysWithValues: baseline.map { ($0.id, $0) })
        isSyncingLayout = true
        layoutSyncCompleted = 0
        layoutSyncTotal = plan.count

        Task { @MainActor [weak self] in
            guard let self else { return }
            await self.dragReorderEngine.applySyncPlan(
                plan,
                itemsByID: itemsByID,
                spacerEngine: self.spacerEngine,
                onProgress: { [weak self] completed, total in
                    self?.layoutSyncCompleted = completed
                    self?.layoutSyncTotal = total
                },
                restoreSpacers: { [weak self] in
                    self?.applyCurrentState()
                }
            )
            try? await Task.sleep(for: .milliseconds(220))
            self.isSyncingLayout = false
            self.layoutSyncCompleted = 0
            self.layoutSyncTotal = 0
            self.draftItems = self.discoveredItems
            self.refreshCatalog()
            if self.expansionState == .expandedFloating {
                self.onShowFloatingBar?()
            }
        }
    }

    func handleHoverOrScrollExpand() {
        refreshPermissionFlags()
        let result = stateMachine.transition(.hoverExpandRequested(
            preferFloating: config.expandMode == .floating,
            isFloatingUnlocked: featureGate.isUnlocked(.floatingBar),
            hasAccessibility: hasAccessibilityPermission
        ))
        if result.state == .expandedFloating || result.state == .expandedInline {
            lastHoverExpandDate = Date()
        }
        applyTransitionResult(result)
    }

    func setDividerPlacement(_ placement: DividerPlacementPreset) {
        config.dividerPlacement = placement
        saveConfig()
        spacerEngine.applyDividerPlacement(placement)
        applyCurrentState()
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            self?.refreshCatalog()
        }
    }

    func collapseBar() {
        let result = stateMachine.transition(.collapseRequested)
        applyTransitionResult(result)
    }

    func collapseBarFromOutside() {
        lastOutsideCollapseDate = Date()
        collapseBar()
    }

    func toggleReordering() {
        let result = stateMachine.transition(.toggleReordering)
        applyTransitionResult(result)
    }

    func togglePrivacyClear() {
        guard featureGate.isUnlocked(.privacyClear) else {
            statusBannerMessage = "Privacy Clear is a Pro feature."
            return
        }
        let result = stateMachine.transition(.togglePrivacyClear)
        applyTransitionResult(result)
    }

    func setPrivacyClear(_ enabled: Bool) {
        guard featureGate.isUnlocked(.privacyClear) else { return }
        let result = stateMachine.transition(.setPrivacyClear(enabled))
        applyTransitionResult(result)
    }

    func openCommandPalette() {
        guard featureGate.isUnlocked(.commandPalette) else { return }
        refreshCatalog()
        onToggleCommandPalette?()
    }

    func triggerMenuBarItem(_ item: MenuBarItemDescriptor, rightClick: Bool) {
        collapseBar()
        recordRecentItem(item.id)

        Task { @MainActor [weak self] in
            guard let self else { return }
            let outcome = await self.clickProxy.trigger(
                item: item,
                rightClick: rightClick,
                spacerEngine: self.spacerEngine,
                restoreLayoutAfterInteraction: { [weak self] in
                    self?.collapseBar()
                }
            )
            if outcome == .permissionRevoked {
                self.refreshPermissionFlags()
            }
        }
    }

    func updateAlias(for itemID: String, alias: String) {
        let trimmed = alias.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            config.customAliases.removeValue(forKey: itemID)
        } else {
            config.customAliases[itemID] = trimmed
        }
        saveConfig()
        refreshCatalog()
    }

    func applySpacingPreset(_ preset: SpacingPreset) {
        guard featureGate.isUnlocked(.spacingCompression) || preset == .systemDefault else { return }
        spacingService.apply(preset)
        config.spacingPreset = preset
        saveConfig()
    }

    func refreshSystemMenuBarForSpacing() {
        try? spacingService.refreshSystemMenuBar()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            try loginItemService.setEnabled(enabled)
            config.launchAtLogin = enabled
            saveConfig()
        } catch {
            statusBannerMessage = error.localizedDescription
        }
    }

    func setIndicatorStyle(_ style: IndicatorStyle) {
        config.indicatorStyle = style
        spacerEngine.setIndicatorStyle(style)
        saveConfig()
    }

    func syncTriggerConfiguration() {
        triggerMonitor.configure(
            hoverEnabled: config.hoverExpandEnabled,
            hoverDelayMs: config.hoverDelayMilliseconds,
            scrollEnabled: config.scrollExpandEnabled,
            autoCollapseSeconds: config.autoCollapseSeconds
        )
        saveConfig()
    }

    func syncPrivacyAutoDetector() {
        privacyAutoDetector.configure(
            mirrorAutoClear: config.autoPrivacyOnMirror,
            appsAutoClear: config.autoPrivacyAppsEnabled,
            watchedBundleIDs: Set(config.watchedPrivacyBundleIDs)
        )
        saveConfig()
    }

    func resetSpacerOrder() {
        spacerEngine.resetOrderToDefaults(placement: config.dividerPlacement)
        applyCurrentState()
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            self?.refreshCatalog()
        }
    }

    func checkForUpdates() async {
        guard let url = URL(string: "https://api.github.com/repos/robin421/MenuClear/releases") else { return }
        lastUpdateResult = await updateChecker.checkForUpdates(
            feedURL: url,
            currentVersion: MenuClearCoreVersion.current
        )
    }

    func saveConfig() {
        try? configStore.save(config)
    }

    // MARK: - Private Helpers

    private func applyCurrentState() {
        let layout = stateMachine.currentLayout
        expansionState = stateMachine.state
        spacerEngine.apply(layout, state: expansionState)
        triggerMonitor.setLocked(layout.lockHoverTriggers)
    }

    private func applyTransitionResult(_ result: StatusBarTransitionResult) {
        expansionState = result.state
        spacerEngine.apply(result.layout, state: result.state)
        triggerMonitor.setLocked(result.layout.lockHoverTriggers)

        if result.state == .expandedFloating {
            // Instant < 4ms open from cached items (zero main-thread AX stall!), then quietly refresh off-thread if stale
            onShowFloatingBar?()
            triggerMonitor.scheduleAutoCollapseIfNeeded()
            refreshCatalog(force: discoveredItems.isEmpty)
            captureOptionalLiveIconsIfEnabled()
        } else {
            onHideFloatingBar?()
            if result.state == .expandedInline {
                triggerMonitor.scheduleAutoCollapseIfNeeded()
            }
        }
    }

    private func captureOptionalLiveIconsIfEnabled() {
        guard config.livePixelIconsEnabled,
              featureGate.isUnlocked(.livePixelIcons),
              let captureHandler = onRequestLiveIconsCapture,
              let (screen, _) = spacerEngine.anchorScreenAndX(),
              let displayID = (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value else {
            livePixelIcons = [:]
            return
        }
        let hiddenItems = discoveredItems.filter { $0.zone == .hidden }
        let screenFrame = screen.frame
        Task { @MainActor [weak self] in
            guard let self else { return }
            self.livePixelIcons = await captureHandler(hiddenItems, displayID, screenFrame)
        }
    }

    private func validateOrderAfterLaunch() {
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(350))
            guard let self else { return }
            if self.spacerEngine.isMainToggleTrappedBehindNotch() {
                self.spacerEngine.applyDividerPlacement(self.config.dividerPlacement)
                self.applyCurrentState()
                try? await Task.sleep(for: .milliseconds(250))
                self.refreshCatalog()
                return
            }
            if let positions = self.spacerEngine.currentSpacerXPositions(),
               case let .inverted(reason) = StatusBarStateMachine.validateSpacerOrder(positions) {
                self.spacerEngine.resetOrderToDefaults(placement: self.config.dividerPlacement)
                self.applyCurrentState()
                self.statusBannerMessage = "Menu bar spacer order was auto-recovered (\(reason))."
            }
            self.refreshCatalog()
        }
    }

    private func recordRecentItem(_ id: String) {
        config.recentItemIDs = [id] + config.recentItemIDs.filter { $0 != id }
        if config.recentItemIDs.count > 6 {
            config.recentItemIDs = Array(config.recentItemIDs.prefix(6))
        }
        saveConfig()
    }
}
