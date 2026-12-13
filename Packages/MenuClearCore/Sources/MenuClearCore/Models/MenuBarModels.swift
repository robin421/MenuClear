import CoreGraphics
import Foundation

public enum MenuBarZone: String, Codable, Sendable, CaseIterable {
    case visible
    case hidden
    case alwaysHidden
    case privacySafe
    case unknown
}

public struct MenuBarItemDescriptor: Identifiable, Hashable, Codable, Sendable {
    public let id: String
    public let pid: Int32
    public let bundleIdentifier: String?
    public let appName: String
    public let itemTitle: String?
    public let axIdentifier: String?
    public let frame: CGRect
    public var zone: MenuBarZone
    public let isSystemItem: Bool
    public var customAlias: String?

    public init(
        id: String,
        pid: Int32,
        bundleIdentifier: String?,
        appName: String,
        itemTitle: String? = nil,
        axIdentifier: String? = nil,
        frame: CGRect = .zero,
        zone: MenuBarZone = .unknown,
        isSystemItem: Bool = false,
        customAlias: String? = nil
    ) {
        self.id = id
        self.pid = pid
        self.bundleIdentifier = bundleIdentifier
        self.appName = appName
        self.itemTitle = itemTitle
        self.axIdentifier = axIdentifier
        self.frame = frame
        self.zone = zone
        self.isSystemItem = isSystemItem
        self.customAlias = customAlias
    }

    public var displaySubtitle: String {
        if let title = itemTitle?.trimmingCharacters(in: .whitespacesAndNewlines), !title.isEmpty {
            return title
        }
        return bundleIdentifier ?? ""
    }
}

public enum BarExpansionState: String, Equatable, Sendable, Codable {
    case collapsed
    case expandedInline
    case expandedFloating
    case reordering
    case privacyCleared
}

public enum ExpandModePreference: String, Codable, Sendable, CaseIterable {
    case floating
    case inline
}

public enum FloatingBarAlignment: String, Codable, Sendable, CaseIterable {
    case centeredUnderNotch
    case underToggleIcon
}

public enum IndicatorStyle: String, Codable, Sendable, CaseIterable {
    case chevron
    case dots
    case capsule
}

public enum SpacingPreset: String, Codable, Sendable, CaseIterable {
    case systemDefault
    case comfortable
    case compact
    case ultraCompact

    public var spacingValue: Int? {
        switch self {
        case .systemDefault: return nil
        case .comfortable: return 10
        case .compact: return 6
        case .ultraCompact: return 2
        }
    }

    public var selectionPaddingValue: Int? {
        switch self {
        case .systemDefault: return nil
        case .comfortable: return 6
        case .compact: return 4
        case .ultraCompact: return 2
        }
    }
}

public struct DisplayGeometry: Equatable, Sendable {
    public let frame: CGRect
    public let visibleFrame: CGRect
    public let safeTopInset: CGFloat
    public let hasNotch: Bool

    public init(frame: CGRect, visibleFrame: CGRect, safeTopInset: CGFloat, hasNotch: Bool) {
        self.frame = frame
        self.visibleFrame = visibleFrame
        self.safeTopInset = safeTopInset
        self.hasNotch = hasNotch
    }
}

public struct SpacerLayout: Equatable, Sendable {
    public let hiddenWidth: CGFloat
    public let alwaysHiddenWidth: CGFloat
    public let privacyWidth: CGFloat
    public let privacyExitDotWidth: CGFloat
    public let lockHoverTriggers: Bool

    public init(
        hiddenWidth: CGFloat,
        alwaysHiddenWidth: CGFloat,
        privacyWidth: CGFloat,
        privacyExitDotWidth: CGFloat,
        lockHoverTriggers: Bool
    ) {
        self.hiddenWidth = hiddenWidth
        self.alwaysHiddenWidth = alwaysHiddenWidth
        self.privacyWidth = privacyWidth
        self.privacyExitDotWidth = privacyExitDotWidth
        self.lockHoverTriggers = lockHoverTriggers
    }

    public static let terminated = SpacerLayout(
        hiddenWidth: 0,
        alwaysHiddenWidth: 0,
        privacyWidth: 0,
        privacyExitDotWidth: 0,
        lockHoverTriggers: true
    )
}

public struct SpacerXPositions: Equatable, Sendable {
    public let alwaysHiddenX: CGFloat
    public let hiddenX: CGFloat
    public let mainToggleX: CGFloat
    public let privacySpacerX: CGFloat
    public let privacyExitX: CGFloat

    public init(
        alwaysHiddenX: CGFloat,
        hiddenX: CGFloat,
        mainToggleX: CGFloat,
        privacySpacerX: CGFloat,
        privacyExitX: CGFloat
    ) {
        self.alwaysHiddenX = alwaysHiddenX
        self.hiddenX = hiddenX
        self.mainToggleX = mainToggleX
        self.privacySpacerX = privacySpacerX
        self.privacyExitX = privacyExitX
    }
}

public enum SpacerOrderValidation: Equatable, Sendable {
    case valid
    case inverted(reason: String)
}
