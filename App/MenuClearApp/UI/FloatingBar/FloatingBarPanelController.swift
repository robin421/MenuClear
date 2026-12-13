import AppKit
import MenuClearCore
import SwiftUI

private final class NonActivatingGlassPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class FloatingBarPanelController {
    private var panel: NonActivatingGlassPanel?
    private weak var coordinator: MenuClearCoordinator?

    init(coordinator: MenuClearCoordinator) {
        self.coordinator = coordinator
    }

    var currentFrame: CGRect? {
        guard let panel, panel.isVisible else { return nil }
        return panel.frame
    }

    func show() {
        guard let coordinator, let (screen, anchorX) = coordinator.spacerEngine.anchorScreenAndX() else { return }

        let rootView = FloatingBarView(coordinator: coordinator)
        let hosting = NSHostingView(rootView: rootView)
        hosting.translatesAutoresizingMaskIntoConstraints = false
        hosting.layoutSubtreeIfNeeded()
        let fitting = hosting.fittingSize
        let panelSize = CGSize(
            width: max(260, min(fitting.width + 12, screen.visibleFrame.width - 40)),
            height: max(50, fitting.height + 6)
        )

        let displayGeometry = DisplayGeometry(
            frame: screen.frame,
            visibleFrame: screen.visibleFrame,
            safeTopInset: screen.safeAreaInsets.top,
            hasNotch: screen.auxiliaryTopLeftArea != nil && screen.safeAreaInsets.top > 0
        )

        let targetFrame = FloatingBarPositioner.frame(
            panelSize: panelSize,
            anchorX: anchorX,
            alignment: coordinator.config.floatingAlignment,
            display: displayGeometry
        )

        if panel == nil {
            let p = NonActivatingGlassPanel(
                contentRect: targetFrame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            p.level = .statusBar
            p.isOpaque = false
            p.backgroundColor = .clear
            p.hasShadow = false
            p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
            panel = p
        }

        guard let panel else { return }
        let alreadyVisible = panel.isVisible
        panel.contentView = hosting
        panel.setFrame(targetFrame, display: true)
        if alreadyVisible {
            panel.alphaValue = 1
            panel.orderFrontRegardless()
            return
        }
        panel.alphaValue = 0
        panel.orderFrontRegardless()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.18
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }
    }

    func hide() {
        guard let panel, panel.isVisible else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.12
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak panel] in
            Task { @MainActor in
                panel?.orderOut(nil)
            }
        })
    }
}
