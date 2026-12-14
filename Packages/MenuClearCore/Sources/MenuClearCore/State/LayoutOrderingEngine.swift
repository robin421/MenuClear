import Foundation

public struct LayoutSyncOperation: Equatable, Sendable {
    public let itemID: String
    public let fromZone: MenuBarZone
    public let toZone: MenuBarZone
    public let beforeItemID: String?

    public init(
        itemID: String,
        fromZone: MenuBarZone,
        toZone: MenuBarZone,
        beforeItemID: String?
    ) {
        self.itemID = itemID
        self.fromZone = fromZone
        self.toZone = toZone
        self.beforeItemID = beforeItemID
    }
}

public enum LayoutOrderingEngine {
    /// Returns true for macOS-locked system extras (Clock, Control Center) that cannot be freely dragged or hidden.
    public static func isSystemPinned(_ item: MenuBarItemDescriptor) -> Bool {
        guard item.isSystemItem else { return false }
        let id = (item.axIdentifier ?? "").lowercased()
        return id.contains("clock") || id.contains("controlcenter") || item.zone == .privacySafe
    }

    /// Moves `itemID` to `toZone` (optionally positioned right before `beforeItemID`) and returns the updated ordered list.
    public static func move(
        itemID: String,
        toZone: MenuBarZone,
        beforeItemID: String?,
        in items: [MenuBarItemDescriptor]
    ) -> [MenuBarItemDescriptor] {
        guard let movingIndex = items.firstIndex(where: { $0.id == itemID }) else { return items }
        var moving = items[movingIndex]
        guard !isSystemPinned(moving) else { return items }

        var remaining = items
        remaining.remove(at: movingIndex)
        moving.zone = toZone

        if let beforeItemID, let targetIndex = remaining.firstIndex(where: { $0.id == beforeItemID }) {
            remaining.insert(moving, at: targetIndex)
        } else if let lastSameZoneIndex = remaining.lastIndex(where: { $0.zone == toZone }) {
            remaining.insert(moving, at: lastSameZoneIndex + 1)
        } else {
            remaining.append(moving)
        }
        return remaining
    }

    /// Sorts items within each zone by `savedOrder`, preserving original X-coordinate order for newly seen items.
    public static func applyCustomOrder(
        items: [MenuBarItemDescriptor],
        savedOrder: [String]
    ) -> [MenuBarItemDescriptor] {
        guard !savedOrder.isEmpty else { return items }
        let rankMap = Dictionary(uniqueKeysWithValues: savedOrder.enumerated().map { ($0.element, $0.offset) })
        let enumerated = items.enumerated().map { ($0.offset, $0.element) }

        return enumerated
            .sorted { lhs, rhs in
                let lRank = rankMap[lhs.1.id] ?? Int.max
                let rRank = rankMap[rhs.1.id] ?? Int.max
                if lRank != rRank { return lRank < rRank }
                return lhs.0 < rhs.0
            }
            .map(\.1)
    }

    /// Computes the exact minimal set of item IDs that changed zone or were reordered in `draft` compared to `baseline`.
    /// Uses Longest Common Subsequence per zone so moving 1 item to the front counts as 1 change (not N).
    public static func changedItemIDs(
        baseline: [MenuBarItemDescriptor],
        draft: [MenuBarItemDescriptor]
    ) -> Set<String> {
        let baseZoneByID = Dictionary(uniqueKeysWithValues: baseline.map { ($0.id, $0.zone) })
        var changed = Set<String>()

        for item in draft where !isSystemPinned(item) {
            if let oldZone = baseZoneByID[item.id], oldZone != item.zone {
                changed.insert(item.id)
            }
        }

        for zone in [MenuBarZone.visible, .hidden, .alwaysHidden] {
            let baseIDs = baseline.filter { $0.zone == zone && !isSystemPinned($0) }.map(\.id)
            let draftIDs = draft.filter { $0.zone == zone && !isSystemPinned($0) }.map(\.id)
            let draftSet = Set(draftIDs)
            let baseSet = Set(baseIDs)

            let keptBase = baseIDs.filter { draftSet.contains($0) }
            let keptDraft = draftIDs.filter { baseSet.contains($0) }
            let lcs = longestCommonSubsequenceSet(keptBase, keptDraft)

            for id in keptDraft where !lcs.contains(id) {
                changed.insert(id)
            }
        }

        return changed
    }

    /// Computes the minimal sequence of physical macOS top-bar `⌘+Drag` operations required to commit `draft`.
    /// Pure in-drawer (.hidden / .alwaysHidden) reorders need ZERO physical drags and return an empty plan.
    public static func computeSyncPlan(
        baseline: [MenuBarItemDescriptor],
        draft: [MenuBarItemDescriptor]
    ) -> [LayoutSyncOperation] {
        let baseByID = Dictionary(uniqueKeysWithValues: baseline.map { ($0.id, $0) })
        var ops: [LayoutSyncOperation] = []

        // 1. Items moving into .alwaysHidden or .hidden from another zone
        for item in draft where !isSystemPinned(item) && (item.zone == .alwaysHidden || item.zone == .hidden) {
            guard let old = baseByID[item.id], old.zone != item.zone else { continue }
            ops.append(LayoutSyncOperation(
                itemID: item.id,
                fromZone: old.zone,
                toZone: item.zone,
                beforeItemID: nil
            ))
        }

        // 2. Items entering .visible OR explicitly reordered within .visible
        let baseVisible = baseline.filter { $0.zone == .visible && !isSystemPinned($0) }.map(\.id)
        let draftVisible = draft.filter { $0.zone == .visible && !isSystemPinned($0) }
        let draftVisibleIDs = draftVisible.map(\.id)
        let draftVisibleSet = Set(draftVisibleIDs)
        let baseVisibleSet = Set(baseVisible)

        let keptBaseVisible = baseVisible.filter { draftVisibleSet.contains($0) }
        let keptDraftVisible = draftVisibleIDs.filter { baseVisibleSet.contains($0) }
        let stableVisibleLCS = longestCommonSubsequenceSet(keptBaseVisible, keptDraftVisible)

        // Emit right-to-left so each item can drop cleanly immediately left of its right neighbor
        for idx in stride(from: draftVisible.count - 1, through: 0, by: -1) {
            let item = draftVisible[idx]
            guard let old = baseByID[item.id] else { continue }
            let needsPhysicalMove = (old.zone != .visible) || !stableVisibleLCS.contains(item.id)
            guard needsPhysicalMove else { continue }

            let rightNeighborID: String? = (idx + 1 < draftVisible.count) ? draftVisible[idx + 1].id : nil
            ops.append(LayoutSyncOperation(
                itemID: item.id,
                fromZone: old.zone,
                toZone: .visible,
                beforeItemID: rightNeighborID
            ))
        }

        return ops
    }

    /// Merges a fresh Accessibility scan into an active unsaved draft without clobbering the user's staged moves.
    public static func mergeFreshScan(
        fresh: [MenuBarItemDescriptor],
        intoDraft draft: [MenuBarItemDescriptor]
    ) -> [MenuBarItemDescriptor] {
        let freshByID = Dictionary(uniqueKeysWithValues: fresh.map { ($0.id, $0) })
        var merged: [MenuBarItemDescriptor] = []
        var seen = Set<String>()

        for staged in draft {
            guard var live = freshByID[staged.id] else { continue }
            if !isSystemPinned(live) {
                live.zone = staged.zone
            }
            merged.append(live)
            seen.insert(live.id)
        }

        for item in fresh where !seen.contains(item.id) {
            merged.append(item)
        }
        return merged
    }

    private static func longestCommonSubsequenceSet(_ a: [String], _ b: [String]) -> Set<String> {
        let n = a.count
        let m = b.count
        guard n > 0 && m > 0 else { return [] }

        var dp = Array(repeating: Array(repeating: 0, count: m + 1), count: n + 1)
        for i in 1...n {
            for j in 1...m {
                if a[i - 1] == b[j - 1] {
                    dp[i][j] = dp[i - 1][j - 1] + 1
                } else {
                    dp[i][j] = max(dp[i - 1][j], dp[i][j - 1])
                }
            }
        }

        var result = Set<String>()
        var i = n
        var j = m
        while i > 0 && j > 0 {
            if a[i - 1] == b[j - 1] {
                result.insert(a[i - 1])
                i -= 1
                j -= 1
            } else if dp[i - 1][j] >= dp[i][j - 1] {
                i -= 1
            } else {
                j -= 1
            }
        }
        return result
    }
}
