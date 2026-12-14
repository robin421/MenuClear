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

    /// Executes a minimal batch of layout changes with ONE spacer reveal and ONE cursor restore
    /// so committing multiple drag-and-drop edits is smooth and fast instead of choppy per-drop drags.
    func applySyncPlan(
        _ operations: [LayoutSyncOperation],
        itemsByID: [String: MenuBarItemDescriptor],
        spacerEngine: StatusBarSpacerEngine,
        onProgress: @escaping @MainActor (Int, Int) -> Void,
        restoreSpacers: @escaping @MainActor () -> Void
    ) async {
        guard !operations.isEmpty else { return }
        guard catalog.isTrusted else { return }
        guard !isDragging else { return }

        isDragging = true
        let savedCursor = CGEvent(source: nil)?.location
        defer {
            if let savedCursor {
                CGWarpMouseCursorPosition(savedCursor)
            }
            isDragging = false
            restoreSpacers()
        }

        let touchesHidden = operations.contains { $0.fromZone != .visible || $0.toZone != .visible }
        let touchesAlways = operations.contains { $0.fromZone == .alwaysHidden || $0.toZone == .alwaysHidden }
        if touchesHidden {
            spacerEngine.applyEphemeralReveal(includeAlwaysHidden: touchesAlways)
            try? await Task.sleep(for: .milliseconds(180))
        }

        let total = operations.count
        for (idx, op) in operations.enumerated() {
            onProgress(idx + 1, total)
            guard let item = itemsByID[op.itemID], !LayoutOrderingEngine.isSystemPinned(item) else { continue }
            guard let element = catalog.liveAXElement(for: item) else { continue }
            let itemFrame = catalog.frame(of: element)
            guard let screen = NSScreen.screens.first(where: {
                $0.frame.minX <= itemFrame.midX && itemFrame.midX <= $0.frame.maxX
            }) ?? NSScreen.main else { continue }

            let beforeNeighbor = op.beforeItemID.flatMap { itemsByID[$0] }
            guard let destinationX = computeDestinationX(
                forZone: op.toZone,
                beforeNeighbor: beforeNeighbor,
                spacerEngine: spacerEngine,
                screen: screen
            ) else { continue }

            if abs(destinationX - itemFrame.midX) < 8 {
                continue
            }

            let barY = max(12, itemFrame.midY)
            await performSyntheticCommandDrag(
                from: CGPoint(x: itemFrame.midX, y: barY),
                to: CGPoint(x: destinationX, y: barY),
                restoreCursorAfter: false
            )
            try? await Task.sleep(for: .milliseconds(150))
        }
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

        await performSyntheticCommandDrag(from: startPt, to: endPt, restoreCursorAfter: true)
        try? await Task.sleep(for: .milliseconds(180))
        return .moved
    }

    private func computeDestinationX(
        forZone: MenuBarZone,
        beforeNeighbor: MenuBarItemDescriptor?,
        spacerEngine: StatusBarSpacerEngine,
        screen: NSScreen
    ) -> CGFloat? {
        guard let positions = spacerEngine.currentSpacerXPositions() else { return nil }
        let visibleMinX = positions.mainToggleX + 28
        let visibleMaxX = positions.privacySpacerX > visibleMinX + 12
            ? positions.privacySpacerX - 10
            : screen.frame.maxX - 180

        // 1. If targeting a specific neighbor currently on-screen inside the target zone, drop right to its left edge.
        if let neighbor = beforeNeighbor,
           let neighborEl = catalog.liveAXElement(for: neighbor) {
            let nf = catalog.frame(of: neighborEl)
            if forZone == .visible, nf.midX >= positions.mainToggleX && nf.midX <= visibleMaxX + 20 {
                return min(visibleMaxX, max(visibleMinX, nf.minX - 6))
            }
            if forZone != .visible, nf.midX > screen.frame.minX + 12 && nf.midX < screen.frame.maxX - 12 {
                return max(screen.frame.minX + 20, nf.minX - 6)
            }
        }

        // 2. Otherwise drop cleanly inside MenuClear's target zone boundaries.
        switch forZone {
        case .visible:
            return min(visibleMaxX, visibleMinX + 8)
        case .hidden:
            // Stay strictly between alwaysHiddenSpacer (left) and hiddenSpacer (right)
            let rightBound = min(positions.hiddenX - 14, positions.mainToggleX - 24)
            let leftBound = max(screen.frame.minX + 24, positions.alwaysHiddenX + 18)
            return rightBound >= leftBound ? rightBound : max(screen.frame.minX + 24, positions.hiddenX - 14)
        case .alwaysHidden:
            return max(screen.frame.minX + 18, positions.alwaysHiddenX - 18)
        case .privacySafe, .unknown:
            return nil
        }
    }

    private func performSyntheticCommandDrag(
        from startPt: CGPoint,
        to endPt: CGPoint,
        restoreCursorAfter: Bool
    ) async {
        let savedCursor = restoreCursorAfter ? CGEvent(source: nil)?.location : nil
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
