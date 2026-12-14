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
    private var hostingView: NSHostingView<FloatingBarView>?
    private weak var coordinator: MenuClearCoordinator?
    private var visibilityGeneration: UInt64 = 0

    init(coordinator: MenuClearCoordinator) {
        self.coordinator = coordinator
    }

    var currentFrame: CGRect? {
        guard let panel, panel.isVisible else { return nil }
        return panel.frame
    }

    var isVisible: Bool {
        panel?.isVisible ?? false
    }

    func show() {
        guard let coordinator, let (screen, anchorX) = coordinator.spacerEngine.anchorScreenAndX() else { return }

        visibilityGeneration &+= 1
        let hosting = ensureHostingView(coordinator: coordinator)
        let targetFrame = computeTargetFrame(hosting: hosting, screen: screen, anchorX: anchorX, coordinator: coordinator)
        let panel = ensurePanel(initialFrame: targetFrame, hosting: hosting)

        if panel.isVisible && panel.alphaValue > 0.9 {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.14
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                panel.animator().setFrame(targetFrame, display: true)
            }
            panel.orderFrontRegardless()
            return
        }

        // Pure GPU-composited fade-in (avoids AppKit's slow ~250ms animated NSWindow setFrame resize timer)
        panel.setFrame(targetFrame, display: true)
        panel.alphaValue = 0
        panel.orderFrontRegardless()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.12
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1
        }
    }

    func updateLayoutIfVisible() {
        guard let panel, panel.isVisible,
              let coordinator,
              let hosting = hostingView,
              let (screen, anchorX) = coordinator.spacerEngine.anchorScreenAndX() else {
            return
        }
        let targetFrame = computeTargetFrame(hosting: hosting, screen: screen, anchorX: anchorX, coordinator: coordinator)
        guard abs(targetFrame.width - panel.frame.width) > 2 || abs(targetFrame.height - panel.frame.height) > 2 else {
            return
        }
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.14
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(targetFrame, display: true)
        }
    }

    func hide() {
        guard let panel, panel.isVisible else { return }
        visibilityGeneration &+= 1
        let expectedGen = visibilityGeneration

        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.09
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self, weak panel] in
            Task { @MainActor in
                guard let self, self.visibilityGeneration == expectedGen else { return }
                panel?.orderOut(nil)
            }
        })
    }

    // MARK: - Helpers

    private func ensureHostingView(coordinator: MenuClearCoordinator) -> NSHostingView<FloatingBarView> {
        if let hostingView {
            return hostingView
        }
        let view = NSHostingView(rootView: FloatingBarView(coordinator: coordinator))
        view.translatesAutoresizingMaskIntoConstraints = false
        self.hostingView = view
        return view
    }

    private func ensurePanel(initialFrame: CGRect, hosting: NSHostingView<FloatingBarView>) -> NonActivatingGlassPanel {
        if let panel {
            if panel.contentView !== hosting {
                panel.contentView = hosting
            }
            return panel
        }
        let p = NonActivatingGlassPanel(
            contentRect: initialFrame,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.level = .statusBar
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = false
        p.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        p.contentView = hosting
        self.panel = p
        return p
    }

    private func computeTargetFrame(
        hosting: NSHostingView<FloatingBarView>,
        screen: NSScreen,
        anchorX: CGFloat,
        coordinator: MenuClearCoordinator
    ) -> CGRect {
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

        return FloatingBarPositioner.frame(
            panelSize: panelSize,
            anchorX: anchorX,
            alignment: coordinator.config.floatingAlignment,
            display: displayGeometry
        )
    }
}
