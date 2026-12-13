import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import MenuClearCore

enum DragReorderOutcome: Equatable, Sendable {
    case moved
    case skippedPinned
    case permissionRequired
    case targetNotOnScreen
}

/// Performs real macOS menu bar item transfers & reordering via synthetic `⌘ + Drag` (`CGEvent`),
/// empirically verified on macOS 26.6.2 (Tahoe) with zero Screen Recording permission.
@MainActor
final class MenuBarDragReorderEngine {
    private let catalog: AccessibilityCatalogEngine
    private var isDragging = false

    init(catalog: AccessibilityCatalogEngine) {
        self.catalog = catalog
    }

    func moveItem(
        _ item: MenuBarItemDescriptor,
        toZone: MenuBarZone,
        beforeNeighbor: MenuBarItemDescriptor?,
        spacerEngine: StatusBarSpacerEngine,
        restoreSpacers: @escaping @MainActor () -> Void
    ) async -> DragReorderOutcome {
        guard !LayoutOrderingEngine.isSystemPinned(item) else { return .skippedPinned }
        guard catalog.isTrusted else { return .permissionRequired }
        guard !isDragging else { return .targetNotOnScreen }

        isDragging = true
        defer {
            isDragging = false
            restoreSpacers()
        }

        // Briefly reveal hidden/always-hidden zones so the target icon sits on-screen for ⌘+Drag.
        let needsReveal = item.zone != .visible || toZone != .visible
        if needsReveal {
            spacerEngine.applyEphemeralReveal(includeAlwaysHidden: item.zone == .alwaysHidden || toZone == .alwaysHidden)
            try? await Task.sleep(for: .milliseconds(160))
        }

        guard let element = catalog.liveAXElement(for: item) else {
            return .targetNotOnScreen
        }
        let itemFrame = catalog.frame(of: element)
        guard let screen = NSScreen.screens.first(where: { $0.frame.minX <= itemFrame.midX && itemFrame.midX <= $0.frame.maxX }) ?? NSScreen.main else {
            return .targetNotOnScreen
        }

        // Compute destination X coordinate in screen space (AX top-left coordinates match CGEvent coordinates!)
        guard let destinationX = computeDestinationX(
            forZone: toZone,
            beforeNeighbor: beforeNeighbor,
            spacerEngine: spacerEngine,
            screen: screen
        ) else {
            return .targetNotOnScreen
        }

        // Avoid tiny no-op drags
        if abs(destinationX - itemFrame.midX) < 8 {
            return .moved
        }

        let barY = max(12, itemFrame.midY)
        let startPt = CGPoint(x: itemFrame.midX, y: barY)
        let endPt = CGPoint(x: destinationX, y: barY)

        await performSyntheticCommandDrag(from: startPt, to: endPt)
        try? await Task.sleep(for: .milliseconds(180))
        return .moved
    }

    private func computeDestinationX(
        forZone: MenuBarZone,
        beforeNeighbor: MenuBarItemDescriptor?,
        spacerEngine: StatusBarSpacerEngine,
        screen: NSScreen
    ) -> CGFloat? {
        // 1. If targeting a specific neighbor that is currently visible on-screen, drop right to its left edge.
        if let neighbor = beforeNeighbor,
           let neighborEl = catalog.liveAXElement(for: neighbor) {
            let nf = catalog.frame(of: neighborEl)
            if nf.midX > screen.frame.minX + 12 && nf.midX < screen.frame.maxX - 12 {
                return max(screen.frame.minX + 20, nf.minX - 6)
            }
        }

        // 2. Otherwise drop cleanly relative to MenuClear's spacer boundaries.
        guard let positions = spacerEngine.currentSpacerXPositions() else { return nil }
        switch forZone {
        case .visible:
            // Drop immediately right of mainToggleItem (inside Visible zone)
            return min(screen.frame.maxX - 180, positions.mainToggleX + 36)
        case .hidden:
            // Drop cleanly left of hiddenSpacer (inside Hidden zone)
            return max(screen.frame.minX + 30, positions.hiddenX - 18)
        case .alwaysHidden:
            // Drop left of alwaysHiddenSpacer
            return max(screen.frame.minX + 20, positions.alwaysHiddenX - 18)
        case .privacySafe, .unknown:
            return nil
        }
    }

    private func performSyntheticCommandDrag(from startPt: CGPoint, to endPt: CGPoint) async {
        let savedCursor = CGEvent(source: nil)?.location
        let src = CGEventSource(stateID: .hidSystemState)

        func post(_ type: CGEventType, at pt: CGPoint, flags: CGEventFlags) {
            if let ev = CGEvent(mouseEventSource: src, mouseType: type, mouseCursorPosition: pt, mouseButton: .left) {
                ev.flags = flags
                ev.post(tap: .cghidEventTap)
            }
        }

        post(.mouseMoved, at: startPt, flags: [])
        try? await Task.sleep(for: .milliseconds(25))
        post(.leftMouseDown, at: startPt, flags: .maskCommand)
        try? await Task.sleep(for: .milliseconds(55))

        let distance = abs(endPt.x - startPt.x)
        let steps = min(18, max(8, Int(distance / 35)))
        for i in 1...steps {
            let t = CGFloat(i) / CGFloat(steps)
            let pt = CGPoint(x: startPt.x + (endPt.x - startPt.x) * t, y: startPt.y)
            post(.leftMouseDragged, at: pt, flags: .maskCommand)
            try? await Task.sleep(for: .milliseconds(14))
        }

        try? await Task.sleep(for: .milliseconds(40))
        post(.leftMouseUp, at: endPt, flags: .maskCommand)

        if let savedCursor {
            CGWarpMouseCursorPosition(savedCursor)
        }
    }
}
