import AppKit
import Foundation

@MainActor
final class TriggerMonitor {
    private var mouseMoveMonitor: Any?
    private var scrollMonitor: Any?
    private var globalClickMonitor: Any?
    private var hoverTask: Task<Void, Never>?
    private var autoCollapseTask: Task<Void, Never>?

    private var hoverEnabled = true
    private var hoverDelayMs = 220
    private var scrollEnabled = true
    private var autoCollapseSeconds = 5
    private var isLocked = false

    var anchorFrameProvider: (() -> CGRect?)?
    var floatingPanelFrameProvider: (() -> CGRect?)?
    var isExpandedProvider: (() -> Bool)?

    var onTriggerExpand: (() -> Void)?
    var onTriggerCollapse: (() -> Void)?
    var onOutsideClick: (() -> Void)?

    func configure(
        hoverEnabled: Bool,
        hoverDelayMs: Int,
        scrollEnabled: Bool,
        autoCollapseSeconds: Int
    ) {
        self.hoverEnabled = hoverEnabled
        self.hoverDelayMs = max(80, hoverDelayMs)
        self.scrollEnabled = scrollEnabled
        self.autoCollapseSeconds = max(0, autoCollapseSeconds)
    }

    func setLocked(_ locked: Bool) {
        isLocked = locked
        if locked {
            hoverTask?.cancel()
            autoCollapseTask?.cancel()
        }
    }

    func start() {
        stop()

        mouseMoveMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleMouseMoved(at: NSEvent.mouseLocation)
            }
        }

        scrollMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.scrollWheel]) { [weak self] event in
            let deltaY = event.scrollingDeltaY
            let loc = NSEvent.mouseLocation
            Task { @MainActor [weak self] in
                self?.handleScroll(deltaY: deltaY, at: loc)
            }
        }

        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            let loc = NSEvent.mouseLocation
            Task { @MainActor [weak self] in
                self?.handleGlobalClick(at: loc)
            }
        }
    }

    func stop() {
        hoverTask?.cancel()
        autoCollapseTask?.cancel()
        if let m = mouseMoveMonitor { NSEvent.removeMonitor(m); mouseMoveMonitor = nil }
        if let s = scrollMonitor { NSEvent.removeMonitor(s); scrollMonitor = nil }
        if let c = globalClickMonitor { NSEvent.removeMonitor(c); globalClickMonitor = nil }
    }

    func scheduleAutoCollapseIfNeeded() {
        autoCollapseTask?.cancel()
        guard autoCollapseSeconds > 0, !isLocked else { return }
        let seconds = autoCollapseSeconds
        autoCollapseTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            guard !Task.isCancelled, let self, !self.isLocked else { return }
            let loc = NSEvent.mouseLocation
            if self.isPointInsideActiveZones(loc) {
                self.scheduleAutoCollapseIfNeeded()
            } else {
                self.onTriggerCollapse?()
            }
        }
    }

    private func handleMouseMoved(at point: CGPoint) {
        guard !isLocked else { return }

        let expanded = isExpandedProvider?() ?? false
        if expanded {
            if isPointInsideActiveZones(point) {
                autoCollapseTask?.cancel()
            } else if autoCollapseTask == nil || autoCollapseTask?.isCancelled == true {
                scheduleAutoCollapseIfNeeded()
            }
            return
        }

        guard hoverEnabled, let anchor = anchorFrameProvider?() else { return }
        let triggerRect = anchor.insetBy(dx: -8, dy: -4)
        if triggerRect.contains(point) {
            if hoverTask == nil {
                let delay = hoverDelayMs
                hoverTask = Task { @MainActor [weak self] in
                    try? await Task.sleep(for: .milliseconds(delay))
                    guard !Task.isCancelled, let self, !self.isLocked else { return }
                    if let currentAnchor = self.anchorFrameProvider?(),
                       currentAnchor.insetBy(dx: -10, dy: -6).contains(NSEvent.mouseLocation) {
                        self.onTriggerExpand?()
                        self.scheduleAutoCollapseIfNeeded()
                    }
                    self.hoverTask = nil
                }
            }
        } else {
            hoverTask?.cancel()
            hoverTask = nil
        }
    }

    private func handleScroll(deltaY: CGFloat, at point: CGPoint) {
        guard scrollEnabled, !isLocked, isPointInMenuBarBand(point) else { return }
        let expanded = isExpandedProvider?() ?? false
        if deltaY > 3 && !expanded {
            onTriggerExpand?()
            scheduleAutoCollapseIfNeeded()
        } else if deltaY < -3 && expanded {
            onTriggerCollapse?()
        }
    }

    private func handleGlobalClick(at point: CGPoint) {
        guard !isLocked, (isExpandedProvider?() ?? false) else { return }
        if !isPointInsideActiveZones(point) {
            onOutsideClick?()
        }
    }

    private func isPointInMenuBarBand(_ point: CGPoint) -> Bool {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) else { return false }
        let barHeight = max(screen.safeAreaInsets.top, 28)
        return point.y >= screen.frame.maxY - barHeight
    }

    private func isPointInsideActiveZones(_ point: CGPoint) -> Bool {
        if isPointInMenuBarBand(point) { return true }
        if let panel = floatingPanelFrameProvider?(), panel.insetBy(dx: -10, dy: -10).contains(point) {
            return true
        }
        return false
    }
}
