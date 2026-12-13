import CoreGraphics
import Foundation

public enum StatusBarEvent: Equatable, Sendable {
    case toggleRequested(preferFloating: Bool, isFloatingUnlocked: Bool, hasAccessibility: Bool)
    case hoverExpandRequested(preferFloating: Bool, isFloatingUnlocked: Bool, hasAccessibility: Bool)
    case collapseRequested
    case toggleReordering
    case togglePrivacyClear
    case setPrivacyClear(Bool)
    case accessibilityRevoked
    case displayWidthChanged(CGFloat)
    case applicationWillTerminate
}

public struct StatusBarTransitionResult: Equatable, Sendable {
    public let state: BarExpansionState
    public let layout: SpacerLayout
    public let downgradedDueToMissingAccessibility: Bool

    public init(
        state: BarExpansionState,
        layout: SpacerLayout,
        downgradedDueToMissingAccessibility: Bool = false
    ) {
        self.state = state
        self.layout = layout
        self.downgradedDueToMissingAccessibility = downgradedDueToMissingAccessibility
    }
}

public struct StatusBarStateMachine: Sendable {
    public private(set) var state: BarExpansionState = .collapsed
    private var stateBeforePrivacyClear: BarExpansionState = .collapsed
    public private(set) var maxDisplayWidth: CGFloat

    public init(maxDisplayWidth: CGFloat = 1512) {
        self.maxDisplayWidth = maxDisplayWidth
    }

    /// Empirical macOS 26 Tahoe safe push width: wide enough to clear the display,
    /// strictly below macOS 26's ~5000pt WindowServer reflow cliff.
    public static func recommendedPushWidth(for maxDisplayWidth: CGFloat) -> CGFloat {
        min(max(maxDisplayWidth + 400, 1800), 3600)
    }

    public var pushWidth: CGFloat {
        Self.recommendedPushWidth(for: maxDisplayWidth)
    }

    public var currentLayout: SpacerLayout {
        layout(for: state)
    }

    public mutating func transition(_ event: StatusBarEvent) -> StatusBarTransitionResult {
        switch event {
        case .applicationWillTerminate:
            state = .collapsed
            return StatusBarTransitionResult(state: state, layout: .terminated)

        case let .displayWidthChanged(width):
            maxDisplayWidth = max(width, 800)
            return StatusBarTransitionResult(state: state, layout: currentLayout)

        case let .toggleRequested(preferFloating, isFloatingUnlocked, hasAccessibility):
            if state == .privacyCleared {
                return transition(.setPrivacyClear(false))
            }
            if state == .collapsed {
                return expand(
                    preferFloating: preferFloating,
                    isFloatingUnlocked: isFloatingUnlocked,
                    hasAccessibility: hasAccessibility
                )
            }
            state = .collapsed
            return StatusBarTransitionResult(state: state, layout: currentLayout)

        case let .hoverExpandRequested(preferFloating, isFloatingUnlocked, hasAccessibility):
            guard state == .collapsed else {
                return StatusBarTransitionResult(state: state, layout: currentLayout)
            }
            return expand(
                preferFloating: preferFloating,
                isFloatingUnlocked: isFloatingUnlocked,
                hasAccessibility: hasAccessibility
            )

        case .collapseRequested:
            guard state != .privacyCleared else {
                return StatusBarTransitionResult(state: state, layout: currentLayout)
            }
            state = .collapsed
            return StatusBarTransitionResult(state: state, layout: currentLayout)

        case .toggleReordering:
            if state == .reordering {
                state = .collapsed
            } else {
                state = .reordering
            }
            return StatusBarTransitionResult(state: state, layout: currentLayout)

        case .togglePrivacyClear:
            return transition(.setPrivacyClear(state != .privacyCleared))

        case let .setPrivacyClear(enabled):
            if enabled {
                if state != .privacyCleared {
                    stateBeforePrivacyClear = state == .reordering ? .collapsed : state
                }
                state = .privacyCleared
            } else if state == .privacyCleared {
                state = stateBeforePrivacyClear == .privacyCleared ? .collapsed : stateBeforePrivacyClear
            }
            return StatusBarTransitionResult(state: state, layout: currentLayout)

        case .accessibilityRevoked:
            if state == .expandedFloating {
                state = .expandedInline
                return StatusBarTransitionResult(
                    state: state,
                    layout: currentLayout,
                    downgradedDueToMissingAccessibility: true
                )
            }
            return StatusBarTransitionResult(state: state, layout: currentLayout)
        }
    }

    private mutating func expand(
        preferFloating: Bool,
        isFloatingUnlocked: Bool,
        hasAccessibility: Bool
    ) -> StatusBarTransitionResult {
        if preferFloating && isFloatingUnlocked {
            if hasAccessibility {
                state = .expandedFloating
                return StatusBarTransitionResult(state: state, layout: currentLayout)
            } else {
                state = .expandedInline
                return StatusBarTransitionResult(
                    state: state,
                    layout: currentLayout,
                    downgradedDueToMissingAccessibility: true
                )
            }
        }
        state = .expandedInline
        return StatusBarTransitionResult(state: state, layout: currentLayout)
    }

    private func layout(for state: BarExpansionState) -> SpacerLayout {
        let push = pushWidth
        switch state {
        case .collapsed:
            return SpacerLayout(
                hiddenWidth: push,
                alwaysHiddenWidth: push,
                privacyWidth: 1,
                privacyExitDotWidth: 1,
                lockHoverTriggers: false
            )
        case .expandedInline:
            return SpacerLayout(
                hiddenWidth: 18,
                alwaysHiddenWidth: push,
                privacyWidth: 1,
                privacyExitDotWidth: 1,
                lockHoverTriggers: false
            )
        case .expandedFloating:
            return SpacerLayout(
                hiddenWidth: push,
                alwaysHiddenWidth: push,
                privacyWidth: 1,
                privacyExitDotWidth: 1,
                lockHoverTriggers: false
            )
        case .reordering:
            return SpacerLayout(
                hiddenWidth: 56,
                alwaysHiddenWidth: 74,
                privacyWidth: 1,
                privacyExitDotWidth: 1,
                lockHoverTriggers: true
            )
        case .privacyCleared:
            return SpacerLayout(
                hiddenWidth: push,
                alwaysHiddenWidth: push,
                privacyWidth: push,
                privacyExitDotWidth: 16,
                lockHoverTriggers: true
            )
        }
    }

    public static func validateSpacerOrder(_ p: SpacerXPositions) -> SpacerOrderValidation {
        if p.alwaysHiddenX > p.hiddenX {
            return .inverted(reason: "alwaysHiddenSpacer is positioned right of hiddenSpacer")
        }
        if p.hiddenX > p.mainToggleX {
            return .inverted(reason: "hiddenSpacer is positioned right of mainToggleItem")
        }
        if p.privacySpacerX < p.mainToggleX {
            return .inverted(reason: "privacySpacer is positioned left of mainToggleItem")
        }
        if p.privacyExitX < p.privacySpacerX {
            return .inverted(reason: "privacyExitDot is positioned left of privacySpacer")
        }
        return .valid
    }
}
