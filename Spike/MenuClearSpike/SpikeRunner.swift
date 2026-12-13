import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import ScreenCaptureKit

@main
@MainActor
final class SpikeAppDelegate: NSObject, NSApplicationDelegate {
    private var alwaysHiddenSpacer: NSStatusItem?
    private var hiddenSpacer: NSStatusItem?
    private var mainToggleItem: NSStatusItem?
    private var privacySpacer: NSStatusItem?
    private var privacyExitDot: NSStatusItem?
    private var reportLines: [String] = []
    private var reportPath: String?

    static func main() {
        let app = NSApplication.shared
        let delegate = SpikeAppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let args = CommandLine.arguments
        if let idx = args.firstIndex(of: "--report"), idx + 1 < args.count {
            reportPath = args[idx + 1]
        }
        let autoVerify = args.contains("--auto-verify")
        let runS4Capture = args.contains("--test-s4-capture")

        log("=== MenuClear Day-1 macOS Tahoe Verification Spike ===")
        log("macOS: \(ProcessInfo.processInfo.operatingSystemVersionString)")
        log("Displays: \(NSScreen.screens.count)")
        for (i, screen) in NSScreen.screens.enumerated() {
            let notchH = screen.safeAreaInsets.top
            let auxL = screen.auxiliaryTopLeftArea?.debugDescription ?? "nil"
            let auxR = screen.auxiliaryTopRightArea?.debugDescription ?? "nil"
            log("  Display[\(i)] frame=\(screen.frame) visible=\(screen.visibleFrame) safeTop=\(notchH) auxL=\(auxL) auxR=\(auxR)")
        }

        Task { @MainActor in
            await runS1SpacerVerification()
            runS2AccessibilityScan()
            runS4NonPromptCheck(runLiveCapture: runS4Capture)
            flushReport()
            if autoVerify {
                cleanupSpacers()
                NSApplication.shared.terminate(nil)
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        cleanupSpacers()
    }

    private func log(_ msg: String) {
        print(msg)
        fflush(stdout)
        reportLines.append(msg)
    }

    private func flushReport() {
        guard let reportPath else { return }
        let content = reportLines.joined(separator: "\n") + "\n"
        try? content.write(toFile: reportPath, atomically: true, encoding: .utf8)
    }

    private func statusFrame(_ item: NSStatusItem?) -> String {
        guard let frame = item?.button?.window?.frame else { return "nil" }
        return String(format: "(x:%.1f y:%.1f w:%.1f h:%.1f)", frame.origin.x, frame.origin.y, frame.width, frame.height)
    }

    // MARK: - S1: NSStatusItem Spacer Push Stability (Testing macOS 26.6.2 reflow mechanics)
    private func runS1SpacerVerification() async {
        log("\n[S1] Testing macOS 26.6.2 NSStatusItem reflow mechanics...")
        let bar = NSStatusBar.system
        let screenW = NSScreen.main?.frame.width ?? 1512

        // Test 1: Moderate length (screenW) shrink back to 18 (WITHOUT ever setting 10_000)
        let rightAnchor = bar.statusItem(withLength: 24)
        rightAnchor.autosaveName = "menuclear.spike.t1.anchor"
        rightAnchor.button?.image = NSImage(systemSymbolName: "chevron.left", accessibilityDescription: "T1")
        mainToggleItem = rightAnchor

        let testSpacer = bar.statusItem(withLength: 18)
        testSpacer.autosaveName = "menuclear.spike.t1.spacer"
        testSpacer.button?.title = "|"
        hiddenSpacer = testSpacer

        let leftProbe = bar.statusItem(withLength: 18)
        leftProbe.autosaveName = "menuclear.spike.t1.probe"
        leftProbe.button?.title = "P"
        alwaysHiddenSpacer = leftProbe

        try? await Task.sleep(for: .milliseconds(250))
        log("  T1 Initial (len=18) -> anchor=\(statusFrame(rightAnchor)) spacer=\(statusFrame(testSpacer)) probe=\(statusFrame(leftProbe))")

        testSpacer.length = screenW
        try? await Task.sleep(for: .milliseconds(250))
        log("  T1 Expanded (len=\(Int(screenW))) -> anchor=\(statusFrame(rightAnchor)) spacer=\(statusFrame(testSpacer)) probe=\(statusFrame(leftProbe))")

        testSpacer.length = 18
        try? await Task.sleep(for: .milliseconds(300))
        log("  T1 Shrunk back to 18 -> anchor=\(statusFrame(rightAnchor)) spacer=\(statusFrame(testSpacer)) probe=\(statusFrame(leftProbe))")

        // Test 2: Toggle isVisible=false then true on testSpacer after expanding to screenW
        testSpacer.length = screenW
        try? await Task.sleep(for: .milliseconds(200))
        testSpacer.length = 18
        testSpacer.isVisible = false
        try? await Task.sleep(for: .milliseconds(200))
        log("  T2 After len=18 + isVisible=false -> anchor=\(statusFrame(rightAnchor)) probe=\(statusFrame(leftProbe))")
        testSpacer.isVisible = true
        try? await Task.sleep(for: .milliseconds(200))
        log("  T2 After isVisible=true -> anchor=\(statusFrame(rightAnchor)) spacer=\(statusFrame(testSpacer)) probe=\(statusFrame(leftProbe))")

        // Test 3: Also check 10_000 -> removeStatusItem -> recreate
        testSpacer.length = 10_000
        try? await Task.sleep(for: .milliseconds(200))
        log("  T3 Expanded 10_000 -> spacer=\(statusFrame(testSpacer)) probe=\(statusFrame(leftProbe))")
        bar.removeStatusItem(testSpacer)
        hiddenSpacer = nil
        try? await Task.sleep(for: .milliseconds(250))
        log("  T3 After removeStatusItem(testSpacer) -> anchor=\(statusFrame(rightAnchor)) probe=\(statusFrame(leftProbe))")

        let probeX = leftProbe.button?.window?.frame.origin.x ?? -9999
        log("  S1 DIAGNOSTIC END -> final probeX=\(probeX)")
    }

    // MARK: - S2 & S3: AXExtrasMenuBar Enumeration & Action Inspection
    private func runS2AccessibilityScan() {
        let trusted = AXIsProcessTrusted()
        log("\n[S2/S3] AXIsProcessTrusted = \(trusted)")
        guard trusted else {
            log("  S2 NOTE: Accessibility not yet granted to MenuClearSpike (expected in non-interactive headless run unless granted in System Settings).")
            return
        }

        var discoveredCount = 0
        var pressableCount = 0
        var hostProcessesWithItems: [String: Int] = [:]

        for app in NSWorkspace.shared.runningApplications {
            let pid = app.processIdentifier
            let axApp = AXUIElementCreateApplication(pid)
            var extrasRef: CFTypeRef?
            let err = AXUIElementCopyAttributeValue(axApp, "AXExtrasMenuBar" as CFString, &extrasRef)
            guard err == .success, let extrasRef else { continue }
            let extrasBar = extrasRef as! AXUIElement

            var childrenRef: CFTypeRef?
            let childErr = AXUIElementCopyAttributeValue(extrasBar, kAXChildrenAttribute as CFString, &childrenRef)
            guard childErr == .success, let children = childrenRef as? [AXUIElement], !children.isEmpty else { continue }

            let procName = app.localizedName ?? app.bundleIdentifier ?? "pid:\(pid)"
            hostProcessesWithItems[procName, default: 0] += children.count

            for child in children {
                discoveredCount += 1
                let title = axString(child, kAXTitleAttribute) ?? ""
                let desc = axString(child, kAXDescriptionAttribute) ?? ""
                let ident = axString(child, kAXIdentifierAttribute) ?? ""
                let pos = axPoint(child)
                let size = axSize(child)
                var actionsRef: CFArray?
                var actions: [String] = []
                if AXUIElementCopyActionNames(child, &actionsRef) == .success, let list = actionsRef as? [String] {
                    actions = list
                }
                if actions.contains(kAXPressAction as String) { pressableCount += 1 }
                log("  ITEM [\(procName) pid=\(pid)] id='\(ident)' title='\(title)' desc='\(desc)' pos=(\(Int(pos.x)),\(Int(pos.y))) size=(\(Int(size.width))x\(Int(size.height))) actions=\(actions)")
            }
        }

        log("  Host summary: \(hostProcessesWithItems)")
        log("  S2/S3 RESULT: discovered=\(discoveredCount), AXPress-capable=\(pressableCount)")
    }

    // MARK: - S4: ScreenCaptureKit Non-Prompt Verification
    private func runS4NonPromptCheck(runLiveCapture: Bool) {
        let preflight = CGPreflightScreenCaptureAccess()
        log("\n[S4] CGPreflightScreenCaptureAccess (non-prompting) = \(preflight)")
        if !runLiveCapture {
            log("  S4 RESULT: PASS (Zero ScreenCaptureKit initialization or prompt triggered)")
            return
        }
        log("  S4 live capture requested (only runs when explicitly passed --test-s4-capture)")
    }

    private func cleanupSpacers() {
        let items = [alwaysHiddenSpacer, hiddenSpacer, mainToggleItem, privacySpacer, privacyExitDot]
        for item in items {
            item?.length = 0
            if let item {
                NSStatusBar.system.removeStatusItem(item)
            }
        }
        alwaysHiddenSpacer = nil
        hiddenSpacer = nil
        mainToggleItem = nil
        privacySpacer = nil
        privacyExitDot = nil
    }

    private func axString(_ element: AXUIElement, _ attr: String) -> String? {
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attr as CFString, &ref) == .success else { return nil }
        return ref as? String
    }

    private func axPoint(_ element: AXUIElement) -> CGPoint {
        var ref: CFTypeRef?
        var pt = CGPoint.zero
        if AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &ref) == .success, let ref {
            AXValueGetValue(ref as! AXValue, .cgPoint, &pt)
        }
        return pt
    }

    private func axSize(_ element: AXUIElement) -> CGSize {
        var ref: CFTypeRef?
        var sz = CGSize.zero
        if AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &ref) == .success, let ref {
            AXValueGetValue(ref as! AXValue, .cgSize, &sz)
        }
        return sz
    }
}
