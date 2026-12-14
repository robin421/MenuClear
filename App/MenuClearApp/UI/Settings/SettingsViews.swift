import MenuClearCore
import SwiftUI

enum SettingsTab: String, CaseIterable, Identifiable {
    case layout
    case general
    case bar
    case privacy
    case spacing
    case advanced

    var id: String { rawValue }

    var localizedTitle: String {
        switch self {
        case .layout: return String(localized: "tab.layout")
        case .general: return String(localized: "tab.general")
        case .bar: return String(localized: "tab.bar")
        case .privacy: return String(localized: "tab.privacy")
        case .spacing: return String(localized: "tab.spacing")
        case .advanced: return String(localized: "tab.advanced")
        }
    }

    var symbolName: String {
        switch self {
        case .layout: return "square.grid.2x2"
        case .general: return "gearshape"
        case .bar: return "menubar.rectangle"
        case .privacy: return "checkmark.shield"
        case .spacing: return "arrow.left.and.right"
        case .advanced: return "lock.shield"
        }
    }
}

struct SettingsRootView: View {
    let coordinator: MenuClearCoordinator
    let liveCaptureService: OptionalLiveIconCaptureService
    @State private var activeTab: SettingsTab = .layout

    var body: some View {
        HStack(spacing: 0) {
            sidebar
            Divider()
            detailPane
        }
        .frame(minWidth: 760, minHeight: 480)
        .tint(BrandTheme.glacialAccent)
    }

    // MARK: - Native Glacial Sidebar (minWidth 218pt for EN/ZH/JA/KO zero-truncation)
    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 10) {
                GlacialCascadeLogoView(size: 34)
                VStack(alignment: .leading, spacing: 1) {
                    Text("MenuClear")
                        .font(.system(size: 14, weight: .semibold))
                    Text(String(localized: "app.subtitle"))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, 26)
            .padding(.horizontal, 10)

            VStack(spacing: 4) {
                ForEach(SettingsTab.allCases) { tab in
                    let isSelected = activeTab == tab
                    Button {
                        activeTab = tab
                    } label: {
                        HStack(spacing: 9) {
                            Image(systemName: tab.symbolName)
                                .font(.system(size: 14, weight: isSelected ? .semibold : .regular))
                                .foregroundStyle(isSelected ? Color.white : .secondary)
                                .frame(width: 18)
                            Text(tab.localizedTitle)
                                .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                                .foregroundStyle(isSelected ? Color.white : .primary)
                                .lineLimit(1)
                            Spacer()
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: 9, style: .continuous)
                                    .fill(BrandTheme.glacialGradient)
                                    .shadow(color: BrandTheme.glacialAccent.opacity(0.28), radius: 6, y: 2)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }

            Spacer()

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(BrandTheme.privacyGreen)
                        .frame(width: 7, height: 7)
                    Text(String(localized: "app.beta.badge"))
                        .font(.system(size: 11.5, weight: .semibold))
                }
                Text(String(localized: "app.beta.desc"))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .background(BrandTheme.cardFill, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(BrandTheme.subtleBorder, lineWidth: 0.75)
            )
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 14)
        .frame(width: 218)
        .background(.ultraThinMaterial)
    }

    // MARK: - Detail Pane
    private var detailPane: some View {
        VStack(spacing: 0) {
            HStack {
                Text(activeTab.localizedTitle)
                    .font(.system(size: 17, weight: .semibold))
                Spacer()
                HStack(spacing: 8) {
                    Button(String(localized: "btn.guide")) {
                        coordinator.onOpenOnboarding?()
                    }
                    .buttonStyle(.bordered)
                    .tint(.primary)
                    .controlSize(.small)
                    .focusEffectDisabled()
                    Button(coordinator.expansionState == .reordering ? String(localized: "btn.done") : String(localized: "btn.organize")) {
                        coordinator.toggleReordering()
                    }
                    .buttonStyle(.bordered)
                    .tint(.primary)
                    .controlSize(.small)
                    .focusEffectDisabled()
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 20)
            .padding(.bottom, 12)

            Divider()

            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    switch activeTab {
                    case .layout:
                        LayoutEditorView(coordinator: coordinator)
                    case .general:
                        GeneralTabView(coordinator: coordinator)
                    case .bar:
                        BarAndSearchTabView(coordinator: coordinator)
                    case .privacy:
                        PrivacyClearTabView(coordinator: coordinator)
                    case .spacing:
                        SpacingTabView(coordinator: coordinator)
                    case .advanced:
                        AdvancedPrivacyTabView(coordinator: coordinator, liveCaptureService: liveCaptureService)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 18)
            }

            if activeTab == .layout && coordinator.hasAccessibilityPermission {
                LayoutCommitFooterBar(coordinator: coordinator)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// MARK: - 1. General Tab
private struct GeneralTabView: View {
    let coordinator: MenuClearCoordinator

    var body: some View {
        TitaniumGroupCard {
            settingRow(
                title: String(localized: "general.login.title"),
                desc: String(localized: "general.login.desc")
            ) {
                Toggle("", isOn: Binding(
                    get: { coordinator.config.launchAtLogin },
                    set: { coordinator.setLaunchAtLogin($0) }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }

            Divider()

            settingRow(
                title: String(localized: "general.indicator.title"),
                desc: String(localized: "general.indicator.desc")
            ) {
                Picker("", selection: Binding(
                    get: { coordinator.config.indicatorStyle },
                    set: { coordinator.setIndicatorStyle($0) }
                )) {
                    Image(systemName: "square.grid.2x2").tag(IndicatorStyle.chevron)
                    Image(systemName: "ellipsis.circle").tag(IndicatorStyle.dots)
                    Image(systemName: "menubar.dock.rectangle").tag(IndicatorStyle.capsule)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 132)
            }
        }

        TitaniumGroupCard {
            settingRow(
                title: String(localized: "general.hover.title"),
                desc: String(localized: "general.hover.desc")
            ) {
                Toggle("", isOn: Binding(
                    get: { coordinator.config.hoverExpandEnabled },
                    set: { coordinator.config.hoverExpandEnabled = $0; coordinator.syncTriggerConfiguration() }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }

            Divider()

            settingRow(
                title: String(localized: "general.scroll.title"),
                desc: String(localized: "general.scroll.desc")
            ) {
                Toggle("", isOn: Binding(
                    get: { coordinator.config.scrollExpandEnabled },
                    set: { coordinator.config.scrollExpandEnabled = $0; coordinator.syncTriggerConfiguration() }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }

            Divider()

            settingRow(
                title: String(localized: "general.autocollapse.title"),
                desc: String(localized: "general.autocollapse.desc")
            ) {
                Picker("", selection: Binding(
                    get: { coordinator.config.autoCollapseSeconds },
                    set: { coordinator.config.autoCollapseSeconds = $0; coordinator.syncTriggerConfiguration() }
                )) {
                    Text("3s").tag(3)
                    Text("5s").tag(5)
                    Text("10s").tag(10)
                    Text(String(localized: "general.autocollapse.manual")).tag(0)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 210)
            }
        }

        TitaniumGroupCard {
            settingRow(
                title: String(localized: "general.updates.title"),
                desc: updateStatusDescription
            ) {
                Button(String(localized: "general.updates.check")) {
                    Task { await coordinator.checkForUpdates() }
                }
                .buttonStyle(.bordered)
                .tint(.primary)
                .controlSize(.small)
            }
        }
    }

    private var updateStatusDescription: String {
        switch coordinator.lastUpdateResult {
        case .none:
            return "MenuClear \(MenuClearCoreVersion.current)"
        case let .upToDate(current):
            return "Up to date (\(current))"
        case let .updateAvailable(version, _):
            return "Update available: \(version)"
        case let .unavailable(reason):
            return reason
        }
    }
}

// MARK: - 2. Bar & Search Tab
private struct BarAndSearchTabView: View {
    let coordinator: MenuClearCoordinator

    var body: some View {
        TitaniumGroupCard {
            settingRow(
                title: String(localized: "bar.mode.title"),
                desc: String(localized: "bar.mode.desc")
            ) {
                Picker("", selection: Binding(
                    get: { coordinator.config.expandMode },
                    set: { coordinator.config.expandMode = $0; coordinator.saveConfig() }
                )) {
                    Text(String(localized: "bar.mode.floating")).tag(ExpandModePreference.floating)
                    Text(String(localized: "bar.mode.inline")).tag(ExpandModePreference.inline)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 196)
            }

            Divider()

            settingRow(
                title: String(localized: "bar.placement.title"),
                desc: String(localized: "bar.placement.desc")
            ) {
                Picker("", selection: Binding(
                    get: { coordinator.config.dividerPlacement },
                    set: { coordinator.setDividerPlacement($0) }
                )) {
                    Text(String(localized: "bar.placement.minimal")).tag(DividerPlacementPreset.minimal)
                    Text(String(localized: "bar.placement.balanced")).tag(DividerPlacementPreset.balanced)
                    Text(String(localized: "bar.placement.spacious")).tag(DividerPlacementPreset.spacious)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 244)
            }

            Divider()

            settingRow(
                title: String(localized: "bar.anchor.title"),
                desc: nil
            ) {
                Picker("", selection: Binding(
                    get: { coordinator.config.floatingAlignment },
                    set: { coordinator.config.floatingAlignment = $0; coordinator.saveConfig() }
                )) {
                    Text(String(localized: "bar.anchor.notch")).tag(FloatingBarAlignment.centeredUnderNotch)
                    Text(String(localized: "bar.anchor.icon")).tag(FloatingBarAlignment.underToggleIcon)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 250)
            }

            Divider()

            settingRow(
                title: String(localized: "bar.tworow.title"),
                desc: nil
            ) {
                Toggle("", isOn: Binding(
                    get: { coordinator.config.twoRowOverflowEnabled },
                    set: { coordinator.config.twoRowOverflowEnabled = $0; coordinator.saveConfig() }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }

            Divider()

            settingRow(
                title: String(localized: "bar.search.title"),
                desc: String(localized: "bar.search.desc")
            ) {
                Button {
                    coordinator.openCommandPalette()
                } label: {
                    KeycapBadge(text: "⌘⇧M")
                }
                .buttonStyle(.plain)
            }
        }

        HStack {
            Text(String(localized: "bar.catalog.title"))
                .font(.system(size: 13, weight: .semibold))
            Spacer()
            Button(String(localized: "bar.catalog.refresh")) {
                coordinator.refreshCatalog()
            }
            .controlSize(.small)
        }

        TitaniumGroupCard {
            if coordinator.discoveredItems.isEmpty {
                HStack {
                    Text(coordinator.hasAccessibilityPermission
                         ? String(localized: "palette.empty")
                         : String(localized: "onboarding.step2.body"))
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                    Spacer()
                    if !coordinator.hasAccessibilityPermission {
                        Button(String(localized: "advanced.tier1.grant")) {
                            coordinator.requestAccessibilityAccess()
                        }
                        .controlSize(.small)
                    }
                }
                .padding(14)
            } else {
                ForEach(Array(coordinator.discoveredItems.prefix(15).enumerated()), id: \.element.id) { idx, item in
                    if idx > 0 { Divider() }
                    CatalogItemRow(coordinator: coordinator, item: item)
                }
            }
        }
    }
}

private struct CatalogItemRow: View {
    let coordinator: MenuClearCoordinator
    let item: MenuBarItemDescriptor
    @State private var aliasDraft: String = ""

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: coordinator.catalogEngine.icon(for: item))
                .resizable()
                .aspectRatio(contentMode: .fit)
                .frame(width: 20, height: 20)

            VStack(alignment: .leading, spacing: 1) {
                Text(item.appName)
                    .font(.system(size: 12.5, weight: .medium))
                    .lineLimit(1)
                if !item.displaySubtitle.isEmpty {
                    Text(item.displaySubtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }

            Spacer()

            ZoneBadgeView(zone: item.zone)

            TextField(String(localized: "bar.catalog.alias"), text: $aliasDraft)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 11.5))
                .frame(width: 108)
                .onSubmit {
                    coordinator.updateAlias(for: item.id, alias: aliasDraft)
                }

            Button(String(localized: "bar.catalog.test")) {
                coordinator.triggerMenuBarItem(item, rightClick: false)
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .onAppear {
            aliasDraft = item.customAlias ?? ""
        }
    }
}

// MARK: - 3. Privacy Clear Tab
private struct PrivacyClearTabView: View {
    let coordinator: MenuClearCoordinator

    private let knownApps: [(id: String, name: String)] = [
        ("us.zoom.xos", "Zoom Workplace"),
        ("com.microsoft.teams2", "Microsoft Teams"),
        ("com.obsproject.obs-studio", "OBS Studio"),
        ("com.timpler.screenstudio", "Screen Studio"),
        ("com.loom.desktop", "Loom"),
        ("pl.maketheweb.cleanshotx", "CleanShot X"),
        ("com.apple.FaceTime", "FaceTime"),
        ("com.apple.QuickTimePlayerX", "QuickTime Player")
    ]

    var body: some View {
        infoBanner(symbol: "checkmark.shield", accent: BrandTheme.glacialAccent, text: String(localized: "privacy.banner"))

        TitaniumGroupCard {
            settingRow(
                title: String(localized: "privacy.now.title"),
                desc: String(localized: "privacy.now.desc")
            ) {
                HStack(spacing: 10) {
                    KeycapBadge(text: "⌘⇧P")
                    Toggle("", isOn: Binding(
                        get: { coordinator.expansionState == .privacyCleared },
                        set: { coordinator.setPrivacyClear($0) }
                    ))
                    .labelsHidden()
                    .toggleStyle(.switch)
                }
            }

            Divider()

            settingRow(
                title: String(localized: "privacy.mirror.title"),
                desc: String(localized: "privacy.mirror.desc")
            ) {
                Toggle("", isOn: Binding(
                    get: { coordinator.config.autoPrivacyOnMirror },
                    set: { coordinator.config.autoPrivacyOnMirror = $0; coordinator.syncPrivacyAutoDetector() }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }
        }

        TitaniumGroupCard {
            settingRow(title: String(localized: "privacy.apps.title"), desc: nil) {
                Toggle("", isOn: Binding(
                    get: { coordinator.config.autoPrivacyAppsEnabled },
                    set: { coordinator.config.autoPrivacyAppsEnabled = $0; coordinator.syncPrivacyAutoDetector() }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }

            Divider()

            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], alignment: .leading, spacing: 8) {
                ForEach(knownApps, id: \.id) { app in
                    Toggle(app.name, isOn: Binding(
                        get: { coordinator.config.watchedPrivacyBundleIDs.contains(app.id) },
                        set: { enabled in
                            if enabled {
                                if !coordinator.config.watchedPrivacyBundleIDs.contains(app.id) {
                                    coordinator.config.watchedPrivacyBundleIDs.append(app.id)
                                }
                            } else {
                                coordinator.config.watchedPrivacyBundleIDs.removeAll { $0 == app.id }
                            }
                            coordinator.syncPrivacyAutoDetector()
                        }
                    ))
                    .font(.system(size: 12.5))
                }
            }
            .padding(14)
            .disabled(!coordinator.config.autoPrivacyAppsEnabled)
            .opacity(coordinator.config.autoPrivacyAppsEnabled ? 1 : 0.5)
        }
    }
}

// MARK: - 4. Spacing Tab
private struct SpacingTabView: View {
    let coordinator: MenuClearCoordinator
    @State private var showRefreshConfirm = false

    private let presets: [(preset: SpacingPreset, titleKey: String, meta: String, dotGap: CGFloat)] = [
        (.systemDefault, "spacing.default", "16pt", 10),
        (.comfortable, "spacing.comfortable", "10pt", 7),
        (.compact, "spacing.compact", "6pt", 4),
        (.ultraCompact, "spacing.ultra", "2pt", 2)
    ]

    var body: some View {
        infoBanner(symbol: "info.circle", accent: BrandTheme.glacialAccent, text: String(localized: "spacing.banner"))

        HStack(spacing: 10) {
            ForEach(presets, id: \.preset) { item in
                let isSelected = coordinator.config.spacingPreset == item.preset
                Button {
                    coordinator.applySpacingPreset(item.preset)
                } label: {
                    VStack(spacing: 6) {
                        HStack(spacing: item.dotGap) {
                            ForEach(0..<4, id: \.self) { _ in
                                Circle().frame(width: 5, height: 5)
                            }
                        }
                        .foregroundStyle(isSelected ? BrandTheme.glacialAccent : .secondary)
                        .frame(height: 16)

                        Text(String(localized: String.LocalizationValue(item.titleKey)))
                            .font(.system(size: 12, weight: .semibold))
                            .lineLimit(1)
                        Text(item.meta)
                            .font(.system(size: 10.5))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .padding(.horizontal, 6)
                    .background(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .fill(isSelected ? BrandTheme.glacialSoft : BrandTheme.cardFill)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(isSelected ? BrandTheme.glacialAccent : BrandTheme.subtleBorder, lineWidth: isSelected ? 1.2 : 0.75)
                    )
                }
                .buttonStyle(.plain)
            }
        }

        TitaniumGroupCard {
            settingRow(title: String(localized: "spacing.refresh"), desc: nil) {
                HStack(spacing: 8) {
                    Button(String(localized: "spacing.restore")) {
                        coordinator.applySpacingPreset(.systemDefault)
                    }
                    .buttonStyle(.bordered)
                    .tint(.primary)
                    .controlSize(.small)

                    Button(String(localized: "spacing.refresh")) {
                        showRefreshConfirm = true
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(BrandTheme.glacialAccent)
                    .controlSize(.small)
                }
            }
        }
        .confirmationDialog(
            String(localized: "spacing.refresh"),
            isPresented: $showRefreshConfirm
        ) {
            Button(String(localized: "spacing.refresh")) {
                coordinator.refreshSystemMenuBarForSpacing()
            }
            Button(String(localized: "btn.done"), role: .cancel) {}
        } message: {
            Text(String(localized: "spacing.banner"))
        }
    }
}

// MARK: - 5. Advanced & Privacy Tab
private struct AdvancedPrivacyTabView: View {
    let coordinator: MenuClearCoordinator
    let liveCaptureService: OptionalLiveIconCaptureService
    @State private var showLivePixelConsent = false

    var body: some View {
        infoBanner(symbol: "checkmark.shield.fill", accent: BrandTheme.privacyGreen, text: String(localized: "advanced.banner"))

        TitaniumGroupCard {
            settingRow(title: String(localized: "advanced.tier0.title"), desc: nil) {
                statusPill(String(localized: "advanced.tier0.badge"), color: BrandTheme.privacyGreen)
            }

            Divider()

            settingRow(title: String(localized: "advanced.tier1.title"), desc: nil) {
                if coordinator.hasAccessibilityPermission {
                    statusPill(String(localized: "advanced.tier1.granted"), color: BrandTheme.privacyGreen)
                } else {
                    HStack(spacing: 8) {
                        Button(String(localized: "advanced.tier1.reset")) {
                            coordinator.resetStaleAccessibilityAndReauthorize()
                        }
                        .buttonStyle(.bordered)
                        .tint(.primary)
                        .controlSize(.small)

                        Button(String(localized: "advanced.tier1.grant")) {
                            coordinator.requestAccessibilityAccess()
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(BrandTheme.glacialAccent)
                        .controlSize(.small)
                    }
                }
            }

            Divider()

            settingRow(title: String(localized: "advanced.tier2.title"), desc: nil) {
                if coordinator.config.livePixelIconsEnabled {
                    statusPill(String(localized: "advanced.tier2.active"), color: BrandTheme.glacialAccent)
                } else {
                    statusPill(String(localized: "advanced.tier2.never"), color: BrandTheme.privacyGreen)
                }
            }
        }

        TitaniumGroupCard {
            settingRow(
                title: String(localized: "advanced.livepixel.title"),
                desc: String(localized: "advanced.livepixel.desc")
            ) {
                Toggle("", isOn: Binding(
                    get: { coordinator.config.livePixelIconsEnabled },
                    set: { newValue in
                        if newValue {
                            showLivePixelConsent = true
                        } else {
                            coordinator.config.livePixelIconsEnabled = false
                            liveCaptureService.isEnabledByUser = false
                            liveCaptureService.invalidateCache()
                            coordinator.livePixelIcons = [:]
                            coordinator.saveConfig()
                        }
                    }
                ))
                .labelsHidden()
                .toggleStyle(.switch)
            }

            Divider()

            settingRow(title: String(localized: "advanced.license.title"), desc: nil) {
                Picker("", selection: Binding(
                    get: { coordinator.previewFreeTier },
                    set: { coordinator.previewFreeTier = $0 }
                )) {
                    Text("Public Beta (Pro)").tag(false)
                    Text("Free Preview").tag(true)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(width: 224)
            }

            Divider()

            settingRow(title: String(localized: "advanced.reset.order"), desc: nil) {
                Button(String(localized: "advanced.reset.order")) {
                    coordinator.resetSpacerOrder()
                }
                .controlSize(.small)
            }
        }
        .alert(String(localized: "consent.title"), isPresented: $showLivePixelConsent) {
            Button(String(localized: "consent.cancel"), role: .cancel) {}
            Button(String(localized: "consent.confirm")) {
                coordinator.config.livePixelIconsEnabled = true
                liveCaptureService.isEnabledByUser = true
                coordinator.saveConfig()
                if !liveCaptureService.hasSystemPermission {
                    _ = liveCaptureService.requestPermissionAfterExplicitConsent()
                }
            }
        } message: {
            Text(String(localized: "consent.body"))
        }
    }

    private func statusPill(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 11.5, weight: .semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(color.opacity(0.15), in: Capsule())
    }
}

// MARK: - Shared Settings Layout Helpers
@ViewBuilder
private func settingRow<Control: View>(
    title: String,
    desc: String?,
    @ViewBuilder control: () -> Control
) -> some View {
    HStack(alignment: .center, spacing: 16) {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 13, weight: .medium))
                .fixedSize(horizontal: false, vertical: true)
            if let desc, !desc.isEmpty {
                Text(desc)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        Spacer(minLength: 8)
        control()
    }
    .padding(.horizontal, 14)
    .padding(.vertical, 11)
}

@ViewBuilder
private func infoBanner(symbol: String, accent: Color, text: String) -> some View {
    HStack(alignment: .top, spacing: 10) {
        Image(systemName: symbol)
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(accent)
            .padding(.top, 1)
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
    }
    .frame(maxWidth: .infinity, alignment: .leading)
    .padding(12)
    .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    .overlay(
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .strokeBorder(accent.opacity(0.28), lineWidth: 0.75)
    )
}
