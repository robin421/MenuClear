import Foundation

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
}
