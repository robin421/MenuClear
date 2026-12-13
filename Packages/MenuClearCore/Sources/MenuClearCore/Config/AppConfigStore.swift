import Foundation

public struct AppConfig: Codable, Equatable, Sendable {
    public static let currentSchemaVersion = 1

    public var schemaVersion: Int
    public var launchAtLogin: Bool
    public var indicatorStyle: IndicatorStyle
    public var hoverExpandEnabled: Bool
    public var hoverDelayMilliseconds: Int
    public var scrollExpandEnabled: Bool
    public var autoCollapseSeconds: Int // 0 = manual
    public var expandMode: ExpandModePreference
    public var floatingAlignment: FloatingBarAlignment
    public var dividerPlacement: DividerPlacementPreset
    public var twoRowOverflowEnabled: Bool
    public var spacingPreset: SpacingPreset
    public var autoPrivacyOnMirror: Bool
    public var autoPrivacyAppsEnabled: Bool
    public var watchedPrivacyBundleIDs: [String]
    public var livePixelIconsEnabled: Bool
    public var hasCompletedOnboarding: Bool
    public var customAliases: [String: String]
    public var lastKnownZones: [String: MenuBarZone]
    public var customItemOrder: [String]
    public var recentItemIDs: [String]

    public init(
        schemaVersion: Int = AppConfig.currentSchemaVersion,
        launchAtLogin: Bool = false,
        indicatorStyle: IndicatorStyle = .chevron,
        hoverExpandEnabled: Bool = false,
        hoverDelayMilliseconds: Int = 350,
        scrollExpandEnabled: Bool = false,
        autoCollapseSeconds: Int = 0,
        expandMode: ExpandModePreference = .floating,
        floatingAlignment: FloatingBarAlignment = .centeredUnderNotch,
        dividerPlacement: DividerPlacementPreset = .balanced,
        twoRowOverflowEnabled: Bool = true,
        spacingPreset: SpacingPreset = .systemDefault,
        autoPrivacyOnMirror: Bool = false,
        autoPrivacyAppsEnabled: Bool = false,
        watchedPrivacyBundleIDs: [String] = AppConfig.defaultMeetingBundleIDs,
        livePixelIconsEnabled: Bool = false,
        hasCompletedOnboarding: Bool = false,
        customAliases: [String: String] = [:],
        lastKnownZones: [String: MenuBarZone] = [:],
        customItemOrder: [String] = [],
        recentItemIDs: [String] = []
    ) {
        self.schemaVersion = schemaVersion
        self.launchAtLogin = launchAtLogin
        self.indicatorStyle = indicatorStyle
        self.hoverExpandEnabled = hoverExpandEnabled
        self.hoverDelayMilliseconds = hoverDelayMilliseconds
        self.scrollExpandEnabled = scrollExpandEnabled
        self.autoCollapseSeconds = autoCollapseSeconds
        self.expandMode = expandMode
        self.floatingAlignment = floatingAlignment
        self.dividerPlacement = dividerPlacement
        self.twoRowOverflowEnabled = twoRowOverflowEnabled
        self.spacingPreset = spacingPreset
        self.autoPrivacyOnMirror = autoPrivacyOnMirror
        self.autoPrivacyAppsEnabled = autoPrivacyAppsEnabled
        self.watchedPrivacyBundleIDs = watchedPrivacyBundleIDs
        self.livePixelIconsEnabled = livePixelIconsEnabled
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.customAliases = customAliases
        self.lastKnownZones = lastKnownZones
        self.customItemOrder = customItemOrder
        self.recentItemIDs = recentItemIDs
    }

    public static let defaultMeetingBundleIDs: [String] = [
        "us.zoom.xos",
        "com.microsoft.teams2",
        "com.apple.FaceTime",
        "com.obsproject.obs-studio",
        "com.loom.desktop",
        "com.timpler.screenstudio",
        "pl.maketheweb.cleanshotx",
        "com.apple.QuickTimePlayerX"
    ]

    public static let `default` = AppConfig()

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppConfig.default
        self.schemaVersion = try c.decodeIfPresent(Int.self, forKey: .schemaVersion) ?? d.schemaVersion
        self.launchAtLogin = try c.decodeIfPresent(Bool.self, forKey: .launchAtLogin) ?? d.launchAtLogin
        self.indicatorStyle = try c.decodeIfPresent(IndicatorStyle.self, forKey: .indicatorStyle) ?? d.indicatorStyle
        self.hoverExpandEnabled = try c.decodeIfPresent(Bool.self, forKey: .hoverExpandEnabled) ?? d.hoverExpandEnabled
        self.hoverDelayMilliseconds = try c.decodeIfPresent(Int.self, forKey: .hoverDelayMilliseconds) ?? d.hoverDelayMilliseconds
        self.scrollExpandEnabled = try c.decodeIfPresent(Bool.self, forKey: .scrollExpandEnabled) ?? d.scrollExpandEnabled
        self.autoCollapseSeconds = try c.decodeIfPresent(Int.self, forKey: .autoCollapseSeconds) ?? d.autoCollapseSeconds
        self.expandMode = try c.decodeIfPresent(ExpandModePreference.self, forKey: .expandMode) ?? d.expandMode
        self.floatingAlignment = try c.decodeIfPresent(FloatingBarAlignment.self, forKey: .floatingAlignment) ?? d.floatingAlignment
        self.dividerPlacement = try c.decodeIfPresent(DividerPlacementPreset.self, forKey: .dividerPlacement) ?? d.dividerPlacement
        self.twoRowOverflowEnabled = try c.decodeIfPresent(Bool.self, forKey: .twoRowOverflowEnabled) ?? d.twoRowOverflowEnabled
        self.spacingPreset = try c.decodeIfPresent(SpacingPreset.self, forKey: .spacingPreset) ?? d.spacingPreset
        self.autoPrivacyOnMirror = try c.decodeIfPresent(Bool.self, forKey: .autoPrivacyOnMirror) ?? d.autoPrivacyOnMirror
        self.autoPrivacyAppsEnabled = try c.decodeIfPresent(Bool.self, forKey: .autoPrivacyAppsEnabled) ?? d.autoPrivacyAppsEnabled
        self.watchedPrivacyBundleIDs = try c.decodeIfPresent([String].self, forKey: .watchedPrivacyBundleIDs) ?? d.watchedPrivacyBundleIDs
        self.livePixelIconsEnabled = try c.decodeIfPresent(Bool.self, forKey: .livePixelIconsEnabled) ?? d.livePixelIconsEnabled
        self.hasCompletedOnboarding = try c.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? d.hasCompletedOnboarding
        self.customAliases = try c.decodeIfPresent([String: String].self, forKey: .customAliases) ?? d.customAliases
        self.lastKnownZones = try c.decodeIfPresent([String: MenuBarZone].self, forKey: .lastKnownZones) ?? d.lastKnownZones
        self.customItemOrder = try c.decodeIfPresent([String].self, forKey: .customItemOrder) ?? d.customItemOrder
        self.recentItemIDs = try c.decodeIfPresent([String].self, forKey: .recentItemIDs) ?? d.recentItemIDs
    }
}

public enum AppConfigLoadResult: Equatable, Sendable {
    case loaded(AppConfig)
    case createdDefault(AppConfig)
    case recoveredDefault(config: AppConfig, backupURL: URL)
}

private struct SchemaProbe: Decodable {
    let schemaVersion: Int
}

public final class AppConfigStore: Sendable {
    public let directoryURL: URL
    public var configURL: URL { directoryURL.appendingPathComponent("config.json") }

    public init(directoryURL: URL = AppConfigStore.defaultDirectoryURL()) {
        self.directoryURL = directoryURL
    }

    public static func defaultDirectoryURL() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("MenuClear", isDirectory: true)
    }

    public func load() -> AppConfigLoadResult {
        let fm = FileManager.default
        guard fm.fileExists(atPath: configURL.path) else {
            return .createdDefault(.default)
        }

        do {
            let data = try Data(contentsOf: configURL)
            let probe = try JSONDecoder().decode(SchemaProbe.self, from: data)
            guard probe.schemaVersion <= AppConfig.currentSchemaVersion else {
                let backup = backupUnreadableFile()
                return .recoveredDefault(config: .default, backupURL: backup)
            }
            let decoded = try JSONDecoder().decode(AppConfig.self, from: data)
            return .loaded(decoded)
        } catch {
            let backup = backupUnreadableFile()
            return .recoveredDefault(config: .default, backupURL: backup)
        }
    }

    public func save(_ config: AppConfig) throws {
        let fm = FileManager.default
        if !fm.fileExists(atPath: directoryURL.path) {
            try fm.createDirectory(at: directoryURL, withIntermediateDirectories: true)
        }
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(config)
        try data.write(to: configURL, options: .atomic)
    }

    /// Preserves unreadable or future-schema files without destroying user data.
    private func backupUnreadableFile() -> URL {
        let stamp = Int(Date().timeIntervalSince1970)
        let backupURL = directoryURL.appendingPathComponent("config.json.backup-\(stamp)-\(UUID().uuidString.prefix(6))")
        let fm = FileManager.default
        try? fm.copyItem(at: configURL, to: backupURL)
        return backupURL
    }
}
