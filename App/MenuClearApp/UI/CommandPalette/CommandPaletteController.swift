import AppKit
import SwiftUI

private final class KeyablePalettePanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class CommandPaletteController: NSObject, NSWindowDelegate {
    private var panel: KeyablePalettePanel?
    private weak var coordinator: MenuClearCoordinator?

    init(coordinator: MenuClearCoordinator) {
        self.coordinator = coordinator
    }

    func toggle() {
        if let panel, panel.isVisible {
            close()
        } else {
            open()
        }
    }

    func open() {
        guard let coordinator else { return }
        let screen = NSScreen.screens.first(where: { $0.frame.contains(NSEvent.mouseLocation) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
        guard let screen else { return }

        let width: CGFloat = 500
        let height: CGFloat = 390
        let originX = screen.frame.midX - width / 2
        let originY = screen.visibleFrame.maxY - height - 92
        let rect = CGRect(x: originX.rounded(), y: originY.rounded(), width: width, height: height)

        if panel == nil {
            let p = KeyablePalettePanel(
                contentRect: rect,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            p.level = .floating
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = false
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
            p.delegate = self
            panel = p
        }

        guard let panel else { return }
        let view = CommandPaletteView(coordinator: coordinator) { [weak self] in
            self?.close()
        }
        panel.contentView = NSHostingView(rootView: view)
        panel.setFrame(rect, display: true)
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func close() {
        panel?.orderOut(nil)
    }

    func windowDidResignKey(_ notification: Notification) {
        close()
    }
}
