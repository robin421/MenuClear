import Foundation

public enum ProFeature: String, CaseIterable, Sendable, Codable {
    case floatingBar
    case commandPalette
    case privacyClear
    case spacingCompression
    case livePixelIcons
}

public enum LicenseStatus: Equatable, Sendable {
    case publicBeta
    case free
    case trial(daysRemaining: Int)
    case pro(licenseKeyMasked: String)
}

public enum LicenseError: Error, Equatable, Sendable {
    case notAvailableInPublicBeta
    case invalidKey
}

public protocol LicenseProviding: Sendable {
    var status: LicenseStatus { get }
    func isUnlocked(_ feature: ProFeature) -> Bool
    func activate(key: String) async throws
    func deactivate() async throws
}

/// v1.0 Public Beta provider: unlocks all Pro features cleanly behind the LicenseProviding contract.
/// Swappable in v1.1 to LemonSqueezyLicenseProvider without modifying any view.
public struct PublicBetaLicenseProvider: LicenseProviding, Sendable {
    public init() {}

    public var status: LicenseStatus { .publicBeta }

    public func isUnlocked(_ feature: ProFeature) -> Bool {
        true
    }

    public func activate(key: String) async throws {
        throw LicenseError.notAvailableInPublicBeta
    }

    public func deactivate() async throws {
        throw LicenseError.notAvailableInPublicBeta
    }
}

/// Local preview provider allowing Free-tier gating verification without network calls.
public struct PreviewFreeLicenseProvider: LicenseProviding, Sendable {
    public init() {}

    public var status: LicenseStatus { .free }

    public func isUnlocked(_ feature: ProFeature) -> Bool {
        false
    }

    public func activate(key: String) async throws {
        throw LicenseError.invalidKey
    }

    public func deactivate() async throws {}
}

public struct FeatureGate: Sendable {
    private let provider: any LicenseProviding

    public init(provider: any LicenseProviding = PublicBetaLicenseProvider()) {
        self.provider = provider
    }

    public var status: LicenseStatus { provider.status }

    public func isUnlocked(_ feature: ProFeature) -> Bool {
        provider.isUnlocked(feature)
    }
}
