import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController {
    private var window: NSWindow?
    private weak var coordinator: MenuClearCoordinator?
    private weak var liveCaptureService: OptionalLiveIconCaptureService?

    init(coordinator: MenuClearCoordinator, liveCaptureService: OptionalLiveIconCaptureService) {
        self.coordinator = coordinator
        self.liveCaptureService = liveCaptureService
    }

    func show() {
        guard let coordinator, let liveCaptureService else { return }
        coordinator.refreshPermissionFlags()
        coordinator.refreshCatalog()

        if let window {
            NSApp.activate(ignoringOtherApps: true)
            window.makeKeyAndOrderFront(nil)
            return
        }

        let rootView = SettingsRootView(
            coordinator: coordinator,
            liveCaptureService: liveCaptureService
        )
        let hosting = NSHostingView(rootView: rootView)
        let win = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 840, height: 556),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        win.minSize = NSSize(width: 760, height: 480)
        win.titleVisibility = .hidden
        win.titlebarAppearsTransparent = true
        win.isMovableByWindowBackground = true
        win.isReleasedWhenClosed = false
        win.center()
        win.contentView = hosting
        self.window = win

        NSApp.activate(ignoringOtherApps: true)
        win.makeKeyAndOrderFront(nil)
    }
}
