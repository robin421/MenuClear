import AppKit
import CoreGraphics
import Foundation
import MenuClearCore
import ScreenCaptureKit

/// Tier 2 Strictly Opt-In Live Pixel Icon Capture Service.
/// Architectural Guarantee (AG1):
/// - Disabled by default (`isEnabledByUser = false`).
/// - Cold launch and normal use NEVER initialize ScreenCaptureKit or call CGRequestScreenCaptureAccess().
/// - Only captures a single on-demand menu-bar strip frame when explicitly enabled by the user.
@MainActor
final class OptionalLiveIconCaptureService {
    var isEnabledByUser: Bool = false

    private var lastCaptureTime: Date = .distantPast
    private var cachedIcons: [String: NSImage] = [:]
    private let cacheTTL: TimeInterval = 2.0

    /// Non-prompting read of system Screen Recording TCC status.
    var hasSystemPermission: Bool {
        CGPreflightScreenCaptureAccess()
    }

    /// MUST only be called after the user confirms the explicit privacy consent modal.
    @discardableResult
    func requestPermissionAfterExplicitConsent() -> Bool {
        CGRequestScreenCaptureAccess()
    }

    func openScreenRecordingSettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_ScreenCapture") {
            NSWorkspace.shared.open(url)
        }
    }

    func invalidateCache() {
        cachedIcons = [:]
        lastCaptureTime = .distantPast
    }

    func captureLiveIcons(
        for items: [MenuBarItemDescriptor],
        displayID: CGDirectDisplayID,
        screenFrame: CGRect
    ) async -> [String: NSImage] {
        // Strict gate: zero ScreenCaptureKit touches when disabled, unpermitted, or when all items are off-screen
        guard isEnabledByUser, hasSystemPermission, !items.isEmpty else {
            return [:]
        }
        let hasOnScreenItems = items.contains { item in
            let localX = item.frame.origin.x - screenFrame.origin.x
            return localX >= 0 && localX + item.frame.width <= screenFrame.width && item.frame.width > 2 && item.frame.height > 2
        }
        guard hasOnScreenItems else {
            return [:]
        }

        if Date().timeIntervalSince(lastCaptureTime) < cacheTTL, !cachedIcons.isEmpty {
            return cachedIcons
        }

        do {
            let shareable = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
            guard let targetDisplay = shareable.displays.first(where: { $0.displayID == displayID }) ?? shareable.displays.first else {
                return [:]
            }

            let stripHeight = min(40.0, Double(targetDisplay.height))
            let filter = SCContentFilter(display: targetDisplay, excludingWindows: [])
            let config = SCStreamConfiguration()
            config.sourceRect = CGRect(x: 0, y: 0, width: Double(targetDisplay.width), height: stripHeight)
            config.width = Int(Double(targetDisplay.width) * 2.0)
            config.height = Int(stripHeight * 2.0)
            config.showsCursor = false

            let stripImage = try await SCScreenshotManager.captureImage(contentFilter: filter, configuration: config)
            let scaleX = CGFloat(stripImage.width) / max(1, CGFloat(targetDisplay.width))
            let scaleY = CGFloat(stripImage.height) / max(1, CGFloat(stripHeight))

            var croppedMap: [String: NSImage] = [:]
            for item in items {
                let localX = item.frame.origin.x - screenFrame.origin.x
                guard localX >= 0, localX + item.frame.width <= CGFloat(targetDisplay.width),
                      item.frame.width > 2, item.frame.height > 2 else { continue }

                let cropRect = CGRect(
                    x: (localX * scaleX).rounded(),
                    y: (max(0, item.frame.origin.y) * scaleY).rounded(),
                    width: (item.frame.width * scaleX).rounded(),
                    height: min(CGFloat(stripImage.height), (item.frame.height * scaleY).rounded())
                )
                if let subCG = stripImage.cropping(to: cropRect) {
                    croppedMap[item.id] = NSImage(cgImage: subCG, size: item.frame.size)
                }
            }

            cachedIcons = croppedMap
            lastCaptureTime = Date()
            return croppedMap
        } catch {
            // Silent graceful fallback to Tier 1 (App Icon + SF Symbol)
            return [:]
        }
    }
}
