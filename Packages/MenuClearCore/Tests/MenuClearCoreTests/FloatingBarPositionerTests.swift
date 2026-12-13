import CoreGraphics
import Testing
@testable import MenuClearCore

@Suite("FloatingBarPositioner")
struct FloatingBarPositionerTests {

    @Test func testNotchCenteredAlignmentAvoidsNotchTopInset() {
        // Real MacBook Pro 14" geometry from Spike report
        let display = DisplayGeometry(
            frame: CGRect(x: 0, y: 0, width: 1512, height: 982),
            visibleFrame: CGRect(x: 0, y: 81, width: 1512, height: 868),
            safeTopInset: 32,
            hasNotch: true
        )
        let size = CGSize(width: 440, height: 48)
        let frame = FloatingBarPositioner.frame(
            panelSize: size,
            anchorX: 1100,
            alignment: .centeredUnderNotch,
            display: display
        )

        #expect(frame.width == 440)
        #expect(frame.height == 48)
        // Horizontally centered on 1512pt screen: (1512 - 440) / 2 = 536
        #expect(frame.origin.x == 536)
        // Below menu bar top (982 - 32 - 6 gap - 48 height = 896)
        #expect(frame.origin.y == 896)
    }

    // Review Focus #3: Heterogeneous multi-monitor with negative X origin & no notch
    @Test func testFloatingBarClampsInsideNegativeOriginExternalDisplay() {
        let externalLeft = DisplayGeometry(
            frame: CGRect(x: -2560, y: 0, width: 2560, height: 1440),
            visibleFrame: CGRect(x: -2560, y: 0, width: 2560, height: 1415),
            safeTopInset: 0,
            hasNotch: false
        )
        let size = CGSize(width: 460, height: 48)
        // Anchor near extreme right edge of external monitor (-20)
        let frame = FloatingBarPositioner.frame(
            panelSize: size,
            anchorX: -20,
            alignment: .underToggleIcon,
            display: externalLeft
        )

        // Must clamp inside [-2560 + 12, 0 - 12] -> maxX <= -12
        #expect(frame.minX >= externalLeft.visibleFrame.minX + 12)
        #expect(frame.maxX <= externalLeft.visibleFrame.maxX - 12)
        // Menu bar height on non-notch display uses visibleFrame.maxY (1415) - 6 gap - 48 = 1361
        #expect(frame.origin.y == 1361)
    }
}
