import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import MenuClearCore

enum ClickProxyOutcome: Equatable, Sendable {
    case triggeredDirectly
    case triggeredAfterEphemeralReveal
    case permissionRevoked
    case elementUnavailable
}

@MainActor
final class ClickProxyOrchestrator {
    private let catalog: AccessibilityCatalogEngine
    private var restoreTask: Task<Void, Never>?

    init(catalog: AccessibilityCatalogEngine) {
        self.catalog = catalog
    }

    /// Triggers a menu bar item via AXPress (left-click) or synthetic CGEvent (right-click / fallback),
    /// using Smart Ephemeral Reveal when the item is currently pushed off-screen.
    func trigger(
        item: MenuBarItemDescriptor,
        rightClick: Bool,
        spacerEngine: StatusBarSpacerEngine,
        restoreLayoutAfterInteraction: @escaping @MainActor () -> Void
    ) async -> ClickProxyOutcome {
        guard catalog.isTrusted else {
            return .permissionRevoked
        }
        guard let element = catalog.liveAXElement(for: item) else {
            return .elementUnavailable
        }

        let currentFrame = catalog.frame(of: element)
        let isOnScreen = isFrameVisibleOnAnyScreen(currentFrame)

        if isOnScreen {
            performClick(on: element, frame: currentFrame, rightClick: rightClick)
            return .triggeredDirectly
        }

        // Item is currently pushed off-screen: reveal briefly, trigger on-screen, then restore after menu closes.
        restoreTask?.cancel()
        spacerEngine.applyEphemeralReveal(includeAlwaysHidden: item.zone == .alwaysHidden)

        // Empirical Tahoe settle window (Day-1 Spike S1 showed reflow commits reliably by ~100-130ms)
        try? await Task.sleep(for: .milliseconds(130))

        guard catalog.isTrusted else {
            restoreLayoutAfterInteraction()
            return .permissionRevoked
        }

        let refreshedElement = catalog.liveAXElement(for: item) ?? element
        let refreshedFrame = catalog.frame(of: refreshedElement)
        performClick(on: refreshedElement, frame: refreshedFrame, rightClick: rightClick)

        // Schedule graceful re-collapse after user finishes interacting with the opened menu/popover
        restoreTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(4))
            guard !Task.isCancelled else { return }
            restoreLayoutAfterInteraction()
        }

        return .triggeredAfterEphemeralReveal
    }

    private func performClick(on element: AXUIElement, frame: CGRect, rightClick: Bool) {
        if !rightClick {
            let err = AXUIElementPerformAction(element, kAXPressAction as CFString)
            if err == .success { return }
        } else {
            let err = AXUIElementPerformAction(element, kAXShowMenuAction as CFString)
            if err == .success { return }
        }

        // Fallback: synthetic CGEvent click at item center + immediate cursor restore
        let center = CGPoint(x: frame.midX, y: frame.midY)
        guard center.x > 0, center.y >= 0 else { return }

        let savedCursor = CGEvent(source: nil)?.location
        let downType: CGEventType = rightClick ? .rightMouseDown : .leftMouseDown
        let upType: CGEventType = rightClick ? .rightMouseUp : .leftMouseUp
        let button: CGMouseButton = rightClick ? .right : .left

        if let down = CGEvent(mouseEventSource: nil, mouseType: downType, mouseCursorPosition: center, mouseButton: button),
           let up = CGEvent(mouseEventSource: nil, mouseType: upType, mouseCursorPosition: center, mouseButton: button) {
            down.post(tap: .cghidEventTap)
            up.post(tap: .cghidEventTap)
        }
        if let savedCursor {
            CGWarpMouseCursorPosition(savedCursor)
        }
    }

    private func isFrameVisibleOnAnyScreen(_ axFrame: CGRect) -> Bool {
        guard axFrame.width > 1, axFrame.height > 1 else { return false }
        // AX coordinates use top-left origin; verify X lies within at least one display's horizontal span
        return NSScreen.screens.contains { screen in
            axFrame.midX >= screen.frame.minX + 8 && axFrame.midX <= screen.frame.maxX - 8
        }
    }
}
