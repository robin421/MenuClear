import Testing
@testable import MenuClearCore

@Suite("SystemItemSymbolMapper")
struct SystemItemSymbolMapperTests {

    @Test func testMapsCoreControlCenterIdentifiersToSFSymbols() {
        let cases: [(axID: String, desc: String, expected: String)] = [
            ("com.apple.menuextra.wifi", "Wi-Fi", "wifi"),
            ("com.apple.menuextra.bluetooth", "Bluetooth", "dot.radiowaves.left.and.right"),
            ("com.apple.menuextra.battery", "电池", "battery.100"),
            ("com.apple.menuextra.sound", "Sound", "speaker.wave.2"),
            ("com.apple.menuextra.focusmodes", "Focus", "moon.fill"),
            ("com.apple.menuextra.display", "Screen Mirroring", "rectangle.on.rectangle"),
            ("com.apple.menuextra.clock", "时钟", "clock"),
            ("com.apple.menuextra.controlcenter", "控制中心", "switch.2"),
            ("com.apple.menuextra.vpn", "VPN", "lock.shield"),
            ("com.apple.menuextra.textinput", "Input Source", "globe")
        ]

        for c in cases {
            let item = MenuBarItemDescriptor(
                id: c.axID,
                pid: 657,
                bundleIdentifier: "com.apple.controlcenter",
                appName: "Control Center",
                itemTitle: c.desc,
                axIdentifier: c.axID,
                isSystemItem: true
            )
            #expect(SystemItemSymbolMapper.symbolName(for: item) == c.expected)
        }
    }

    @Test func testMapsLocalizedSystemDescriptionsWhenIdentifierEmpty() {
        let spotlight = MenuBarItemDescriptor(
            id: "spotlight",
            pid: 936,
            bundleIdentifier: "com.apple.Spotlight",
            appName: "聚焦",
            itemTitle: "Spotlight",
            isSystemItem: true
        )
        #expect(SystemItemSymbolMapper.symbolName(for: spotlight) == "magnifyingglass")

        let inputMenu = MenuBarItemDescriptor(
            id: "ime",
            pid: 846,
            bundleIdentifier: "com.apple.TextInputMenuAgent",
            appName: "TextInputMenuAgent",
            isSystemItem: true
        )
        #expect(SystemItemSymbolMapper.symbolName(for: inputMenu) == "globe")
    }

    @Test func testReturnsNilForThirdPartyAppItems() {
        let thirdParty = MenuBarItemDescriptor(
            id: "slack",
            pid: 500,
            bundleIdentifier: "com.tinyspeck.slackmacgap",
            appName: "Slack",
            isSystemItem: false
        )
        #expect(SystemItemSymbolMapper.symbolName(for: thirdParty) == nil)
    }
}
