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
    public var twoRowOverflowEnabled: Bool
    public var spacingPreset: SpacingPreset
    public var autoPrivacyOnMirror: Bool
    public var autoPrivacyAppsEnabled: Bool
    public var watchedPrivacyBundleIDs: [String]
    public var livePixelIconsEnabled: Bool
    public var hasCompletedOnboarding: Bool
    public var customAliases: [String: String]
    public var lastKnownZones: [String: MenuBarZone]
    public var recentItemIDs: [String]

    public init(
        schemaVersion: Int = AppConfig.currentSchemaVersion,
        launchAtLogin: Bool = false,
        indicatorStyle: IndicatorStyle = .chevron,
        hoverExpandEnabled: Bool = true,
        hoverDelayMilliseconds: Int = 220,
        scrollExpandEnabled: Bool = true,
        autoCollapseSeconds: Int = 5,
        expandMode: ExpandModePreference = .floating,
        floatingAlignment: FloatingBarAlignment = .centeredUnderNotch,
        twoRowOverflowEnabled: Bool = true,
        spacingPreset: SpacingPreset = .systemDefault,
        autoPrivacyOnMirror: Bool = false,
        autoPrivacyAppsEnabled: Bool = false,
        watchedPrivacyBundleIDs: [String] = AppConfig.defaultMeetingBundleIDs,
        livePixelIconsEnabled: Bool = false,
        hasCompletedOnboarding: Bool = false,
        customAliases: [String: String] = [:],
        lastKnownZones: [String: MenuBarZone] = [:],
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
        self.twoRowOverflowEnabled = twoRowOverflowEnabled
        self.spacingPreset = spacingPreset
        self.autoPrivacyOnMirror = autoPrivacyOnMirror
        self.autoPrivacyAppsEnabled = autoPrivacyAppsEnabled
        self.watchedPrivacyBundleIDs = watchedPrivacyBundleIDs
        self.livePixelIconsEnabled = livePixelIconsEnabled
        self.hasCompletedOnboarding = hasCompletedOnboarding
        self.customAliases = customAliases
        self.lastKnownZones = lastKnownZones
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
