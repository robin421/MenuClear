import CoreGraphics
import Testing
@testable import MenuClearCore

@Suite("LayoutOrderingEngine")
struct LayoutOrderingEngineTests {

    private func makeItems() -> [MenuBarItemDescriptor] {
        [
            MenuBarItemDescriptor(id: "appA", pid: 1, bundleIdentifier: "com.a", appName: "Alpha", frame: CGRect(x: 100, y: 4, width: 24, height: 24), zone: .hidden),
            MenuBarItemDescriptor(id: "appB", pid: 2, bundleIdentifier: "com.b", appName: "Beta", frame: CGRect(x: 140, y: 4, width: 24, height: 24), zone: .hidden),
            MenuBarItemDescriptor(id: "appC", pid: 3, bundleIdentifier: "com.c", appName: "Gamma", frame: CGRect(x: 1080, y: 4, width: 24, height: 24), zone: .visible),
            MenuBarItemDescriptor(id: "appD", pid: 4, bundleIdentifier: "com.d", appName: "Delta", frame: CGRect(x: 1120, y: 4, width: 24, height: 24), zone: .visible),
            MenuBarItemDescriptor(id: "clock", pid: 5, bundleIdentifier: "com.apple.controlcenter", appName: "Clock", axIdentifier: "com.apple.menuextra.clock", frame: CGRect(x: 1367, y: 4, width: 140, height: 22), zone: .privacySafe, isSystemItem: true)
        ]
    }

    @Test func testMoveHiddenItemIntoVisibleAtSpecificIndex() {
        let items = makeItems()
        let updated = LayoutOrderingEngine.move(
            itemID: "appA",
            toZone: .visible,
            beforeItemID: "appD",
            in: items
        )
        let visibleIDs = updated.filter { $0.zone == .visible }.map(\.id)
        let hiddenIDs = updated.filter { $0.zone == .hidden }.map(\.id)

        #expect(visibleIDs == ["appC", "appA", "appD"])
        #expect(hiddenIDs == ["appB"])
    }

    @Test func testReorderWithinSameZone() {
        let items = makeItems()
        let updated = LayoutOrderingEngine.move(
            itemID: "appB",
            toZone: .hidden,
            beforeItemID: "appA",
            in: items
        )
        let hiddenIDs = updated.filter { $0.zone == .hidden }.map(\.id)
        #expect(hiddenIDs == ["appB", "appA"])
    }

    @Test func testPinnedSystemItemsCannotBeMovedOutOfPrivacySafe() {
        let items = makeItems()
        let updated = LayoutOrderingEngine.move(
            itemID: "clock",
            toZone: .hidden,
            beforeItemID: nil,
            in: items
        )
        #expect(updated.first(where: { $0.id == "clock" })?.zone == .privacySafe)
    }

    @Test func testApplyCustomOrderPreservesUserSortAndAppendsNewItems() {
        let items = makeItems()
        let sorted = LayoutOrderingEngine.applyCustomOrder(
            items: items,
            savedOrder: ["appB", "appD", "appA"]
        )
        let hiddenIDs = sorted.filter { $0.zone == .hidden }.map(\.id)
        let visibleIDs = sorted.filter { $0.zone == .visible }.map(\.id)

        #expect(hiddenIDs == ["appB", "appA"])
        #expect(visibleIDs == ["appD", "appC"])
    }
}
