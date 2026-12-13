import CoreGraphics
import Foundation

public enum FloatingBarPositioner {
    public static let topGap: CGFloat = 6
    public static let horizontalEdgeInset: CGFloat = 12

    public static func frame(
        panelSize: CGSize,
        anchorX: CGFloat,
        alignment: FloatingBarAlignment,
        display: DisplayGeometry
    ) -> CGRect {
        let rawX: CGFloat
        switch alignment {
        case .centeredUnderNotch:
            if display.hasNotch {
                rawX = display.frame.midX - panelSize.width / 2
            } else {
                rawX = anchorX - panelSize.width / 2
            }
        case .underToggleIcon:
            rawX = anchorX - panelSize.width / 2
        }

        let minX = display.visibleFrame.minX + horizontalEdgeInset
        let maxX = max(minX, display.visibleFrame.maxX - panelSize.width - horizontalEdgeInset)
        let clampedX = min(max(rawX, minX), maxX)

        // Cocoa bottom-left coordinate system: menu bar bottom sits at either
        // display.frame.maxY - safeTopInset (notch screen) or display.visibleFrame.maxY (external screen).
        let menuBarBottomY: CGFloat
        if display.hasNotch && display.safeTopInset > 0 {
            menuBarBottomY = display.frame.maxY - display.safeTopInset
        } else {
            menuBarBottomY = display.visibleFrame.maxY
        }

        let rawY = menuBarBottomY - topGap - panelSize.height
        let clampedY = max(display.visibleFrame.minY + topGap, rawY)

        return CGRect(
            x: clampedX.rounded(),
            y: clampedY.rounded(),
            width: panelSize.width,
            height: panelSize.height
        )
    }
}
