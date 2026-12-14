import AppKit
import Foundation

@MainActor
final class TriggerMonitor {
    private var isStarted = false
    private var mouseMoveMonitor: Any?
    private var scrollMonitor: Any?
    private var globalClickMonitor: Any?
    private var localClickMonitor: Any?
    private var globalKeyMonitor: Any?
    private var localKeyMonitor: Any?
    private var hoverTask: Task<Void, Never>?
    private var autoCollapseTask: Task<Void, Never>?

    private var hoverEnabled = false
    private var hoverDelayMs = 350
    private var scrollEnabled = false
    private var autoCollapseSeconds = 0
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
        if isStarted {
            syncOptionalMotionMonitors()
        }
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
        isStarted = true

        // 1. Global clicks outside MenuClear (other apps / desktop / other menu bar items)
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            let loc = NSEvent.mouseLocation
            Task { @MainActor [weak self] in
                self?.handlePointerDown(at: loc)
            }
        }

        // 2. Local clicks inside MenuClear's own windows (e.g., clicking Settings window while Floating Bar is open!)
        localClickMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] event in
            let loc = NSEvent.mouseLocation
            Task { @MainActor [weak self] in
                self?.handlePointerDown(at: loc)
            }
            return event
        }

        // 3. Escape key (global + local) always closes the open Floating Bar cleanly
        globalKeyMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            if event.keyCode == 53 {
                Task { @MainActor [weak self] in
                    self?.handleEscapeKey()
                }
            }
        }
        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            if event.keyCode == 53, (self?.isExpandedProvider?() ?? false) {
                self?.handleEscapeKey()
                return nil
            }
            return event
        }

        syncOptionalMotionMonitors()
    }

    func stop() {
        isStarted = false
        hoverTask?.cancel()
        autoCollapseTask?.cancel()
        removeOptionalMotionMonitors()
        if let c = globalClickMonitor { NSEvent.removeMonitor(c); globalClickMonitor = nil }
        if let lc = localClickMonitor { NSEvent.removeMonitor(lc); localClickMonitor = nil }
        if let gk = globalKeyMonitor { NSEvent.removeMonitor(gk); globalKeyMonitor = nil }
        if let lk = localKeyMonitor { NSEvent.removeMonitor(lk); localKeyMonitor = nil }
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

    // MARK: - Optional Motion Monitors (0 wakeups when hover & scroll are off!)

    private func syncOptionalMotionMonitors() {
        let needsMouseMove = hoverEnabled || autoCollapseSeconds > 0
        if needsMouseMove && mouseMoveMonitor == nil {
            mouseMoveMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.handleMouseMoved(at: NSEvent.mouseLocation)
                }
            }
        } else if !needsMouseMove, let m = mouseMoveMonitor {
            NSEvent.removeMonitor(m)
            mouseMoveMonitor = nil
            hoverTask?.cancel()
            hoverTask = nil
        }

        if scrollEnabled && scrollMonitor == nil {
            scrollMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.scrollWheel]) { [weak self] event in
                let deltaY = event.scrollingDeltaY
                let loc = NSEvent.mouseLocation
                Task { @MainActor [weak self] in
                    self?.handleScroll(deltaY: deltaY, at: loc)
                }
            }
        } else if !scrollEnabled, let s = scrollMonitor {
            NSEvent.removeMonitor(s)
            scrollMonitor = nil
        }
    }

    private func removeOptionalMotionMonitors() {
        if let m = mouseMoveMonitor { NSEvent.removeMonitor(m); mouseMoveMonitor = nil }
        if let s = scrollMonitor { NSEvent.removeMonitor(s); scrollMonitor = nil }
    }

    // MARK: - Event Handlers

    private func handleMouseMoved(at point: CGPoint) {
        guard !isLocked else { return }

        let expanded = isExpandedProvider?() ?? false
        if expanded {
            if isPointInsideActiveZones(point) {
                autoCollapseTask?.cancel()
            } else if autoCollapseSeconds > 0 && (autoCollapseTask == nil || autoCollapseTask?.isCancelled == true) {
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

    private func handlePointerDown(at point: CGPoint) {
        guard !isLocked, (isExpandedProvider?() ?? false) else { return }
        // Ignore clicks on our own status bar button (let its own action toggle cleanly without racing!)
        if let anchor = anchorFrameProvider?(), anchor.insetBy(dx: -8, dy: -8).contains(point) {
            return
        }
        // Ignore clicks inside the open Floating Drawer panel itself
        if let panel = floatingPanelFrameProvider?(), panel.insetBy(dx: -4, dy: -4).contains(point) {
            return
        }
        // Any click anywhere else (other app, desktop, MenuClear Settings window, or other menu bar icons) closes immediately!
        onOutsideClick?()
    }

    private func handleEscapeKey() {
        guard !isLocked, (isExpandedProvider?() ?? false) else { return }
        onOutsideClick?()
    }

    private func isPointInMenuBarBand(_ point: CGPoint) -> Bool {
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) else { return false }
        let barHeight = max(screen.safeAreaInsets.top + 8, 38)
        return point.y >= screen.frame.maxY - barHeight
    }

    private func isPointInsideActiveZones(_ point: CGPoint) -> Bool {
        if let anchor = anchorFrameProvider?(), anchor.insetBy(dx: -8, dy: -8).contains(point) {
            return true
        }
        if let panel = floatingPanelFrameProvider?(), panel.insetBy(dx: -10, dy: -10).contains(point) {
            return true
        }
        return false
    }
}
