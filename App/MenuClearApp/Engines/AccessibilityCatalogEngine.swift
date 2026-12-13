import AppKit
import ApplicationServices
import Foundation
import MenuClearCore

@MainActor
final class AccessibilityCatalogEngine {
    private var launchObserver: NSObjectProtocol?
    private var terminateObserver: NSObjectProtocol?
    private var debounceTask: Task<Void, Never>?
    private var zoneSnapshotCache: [String: MenuBarZone] = [:]

    var onCatalogInvalidated: (() -> Void)?

    var isTrusted: Bool {
        AXIsProcessTrusted()
    }

    func requestPermissionPrompt() {
        let key = "AXTrustedCheckOptionPrompt" as CFString
        let options = [key: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    /// Uses Apple's documented `/usr/bin/tccutil` strictly on this app's own bundle ID
    /// to clear stale pre-signing CDHash records that System Settings toggle Off/On cannot replace.
    func resetOwnStalePermissionRecord() async -> Bool {
        guard let bundleID = Bundle.main.bundleIdentifier, !bundleID.isEmpty else { return false }
        return await Task.detached(priority: .userInitiated) {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/tccutil")
            process.arguments = ["reset", "Accessibility", bundleID]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe
            do {
                try process.run()
                process.waitUntilExit()
                return process.terminationStatus == 0
            } catch {
                return false
            }
        }.value
    }

    func seedZoneCache(_ cache: [String: MenuBarZone]) {
        zoneSnapshotCache = cache
    }

    func currentZoneCache() -> [String: MenuBarZone] {
        zoneSnapshotCache
    }

    func startObservingWorkspace() {
        stopObservingWorkspace()
        let center = NSWorkspace.shared.notificationCenter
        launchObserver = center.addObserver(
            forName: NSWorkspace.didLaunchApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.scheduleDebouncedInvalidation()
            }
        }
        terminateObserver = center.addObserver(
            forName: NSWorkspace.didTerminateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.scheduleDebouncedInvalidation()
            }
        }
    }

    func stopObservingWorkspace() {
        debounceTask?.cancel()
        let center = NSWorkspace.shared.notificationCenter
        if let l = launchObserver { center.removeObserver(l); launchObserver = nil }
        if let t = terminateObserver { center.removeObserver(t); terminateObserver = nil }
    }

    private func scheduleDebouncedInvalidation() {
        debounceTask?.cancel()
        debounceTask = Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(500))
            guard !Task.isCancelled else { return }
            self?.onCatalogInvalidated?()
        }
    }

    /// Scans AXExtrasMenuBar across running apps without touching Screen Recording APIs.
    /// Applies Day-1 Spike S2 empirical filters: strips ControlCenter 0x0 ghost items & self PID.
    func scanMenuBarItems(
        spacers: SpacerXPositions?,
        aliases: [String: String],
        isCollapsed: Bool
    ) -> [MenuBarItemDescriptor] {
        guard isTrusted else { return [] }

        let selfPID = ProcessInfo.processInfo.processIdentifier
        var results: [MenuBarItemDescriptor] = []

        for app in NSWorkspace.shared.runningApplications {
            let pid = app.processIdentifier
            if pid == selfPID { continue }

            let axApp = AXUIElementCreateApplication(pid)
            var extrasRef: CFTypeRef?
            let err = AXUIElementCopyAttributeValue(axApp, "AXExtrasMenuBar" as CFString, &extrasRef)
            guard err == .success, let extrasRef else { continue }
            let extrasBar = extrasRef as! AXUIElement

            var childrenRef: CFTypeRef?
            let childErr = AXUIElementCopyAttributeValue(extrasBar, kAXChildrenAttribute as CFString, &childrenRef)
            guard childErr == .success, let children = childrenRef as? [AXUIElement], !children.isEmpty else {
                continue
            }

            let bundleID = app.bundleIdentifier
            let appName = app.localizedName ?? bundleID ?? "App (\(pid))"
            let isSystem = Self.isSystemBundle(bundleID)

            for (index, child) in children.enumerated() {
                let pos = axPoint(child)
                let size = axSize(child)

                // Day-1 Spike S2 fix: macOS 26 ControlCenter emits ~25 empty 0x0 ghost children
                if size.width <= 1 || size.height <= 1 { continue }

                let axID = axString(child, kAXIdentifierAttribute)?.trimmingCharacters(in: .whitespacesAndNewlines)
                let rawTitle = axString(child, kAXTitleAttribute)?.trimmingCharacters(in: .whitespacesAndNewlines)
                let rawDesc = axString(child, kAXDescriptionAttribute)?.trimmingCharacters(in: .whitespacesAndNewlines)
                let rawHelp = axString(child, kAXHelpAttribute)?.trimmingCharacters(in: .whitespacesAndNewlines)

                let bestTitle = [rawDesc, rawTitle, rawHelp]
                    .compactMap { $0 }
                    .first(where: { !$0.isEmpty })

                let stableKey = Self.makeStableID(
                    bundleID: bundleID,
                    appName: appName,
                    axIdentifier: axID,
                    index: index
                )
                let frame = CGRect(origin: pos, size: size)
                let zone = classifyZone(
                    stableID: stableKey,
                    itemX: pos.x,
                    spacers: spacers,
                    isCollapsed: isCollapsed,
                    isSystem: isSystem,
                    axID: axID
                )
                zoneSnapshotCache[stableKey] = zone

                let alias = aliases[stableKey] ?? (bundleID.flatMap { aliases[$0] })
                let descriptor = MenuBarItemDescriptor(
                    id: stableKey,
                    pid: pid,
                    bundleIdentifier: bundleID,
                    appName: appName,
                    itemTitle: bestTitle,
                    axIdentifier: axID?.isEmpty == true ? nil : axID,
                    frame: frame,
                    zone: zone,
                    isSystemItem: isSystem,
                    customAlias: alias
                )
                results.append(descriptor)
            }
        }

        // Order consistently left-to-right by X coordinate
        return results.sorted { $0.frame.origin.x < $1.frame.origin.x }
    }

    func icon(for item: MenuBarItemDescriptor) -> NSImage {
        if let symbolName = SystemItemSymbolMapper.symbolName(for: item) {
            let config = NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)
            if let img = NSImage(systemSymbolName: symbolName, accessibilityDescription: item.appName)?
                .withSymbolConfiguration(config) {
                img.isTemplate = true
                return img
            }
        }
        if let app = NSRunningApplication(processIdentifier: item.pid), let appIcon = app.icon {
            let copy = appIcon.copy() as? NSImage ?? appIcon
            copy.size = NSSize(width: 22, height: 22)
            return copy
        }
        let fallback = NSImage(systemSymbolName: "app.dashed", accessibilityDescription: item.appName)
            ?? NSImage(size: NSSize(width: 20, height: 20))
        fallback.isTemplate = true
        return fallback
    }

    /// Finds the live AXUIElement matching a descriptor for click-proxy execution.
    func liveAXElement(for item: MenuBarItemDescriptor) -> AXUIElement? {
        guard isTrusted else { return nil }
        let axApp = AXUIElementCreateApplication(item.pid)
        var extrasRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(axApp, "AXExtrasMenuBar" as CFString, &extrasRef) == .success,
              let extrasRef else { return nil }
        let extrasBar = extrasRef as! AXUIElement

        var childrenRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(extrasBar, kAXChildrenAttribute as CFString, &childrenRef) == .success,
              let children = childrenRef as? [AXUIElement] else { return nil }

        let validChildren = children.filter {
            let s = axSize($0)
            return s.width > 1 && s.height > 1
        }

        if let targetAXID = item.axIdentifier, !targetAXID.isEmpty,
           let matched = validChildren.first(where: { axString($0, kAXIdentifierAttribute) == targetAXID }) {
            return matched
        }
        if let targetTitle = item.itemTitle, !targetTitle.isEmpty,
           let matched = validChildren.first(where: {
               axString($0, kAXDescriptionAttribute) == targetTitle || axString($0, kAXTitleAttribute) == targetTitle
           }) {
            return matched
        }
        return validChildren.first
    }

    func frame(of element: AXUIElement) -> CGRect {
        CGRect(origin: axPoint(element), size: axSize(element))
    }

    // MARK: - Classification & Helpers

    private func classifyZone(
        stableID: String,
        itemX: CGFloat,
        spacers: SpacerXPositions?,
        isCollapsed: Bool,
        isSystem: Bool,
        axID: String?
    ) -> MenuBarZone {
        if isSystem, let axID, axID.contains("clock") || axID.contains("controlcenter") {
            return .privacySafe
        }
        guard let spacers else {
            return zoneSnapshotCache[stableID] ?? .visible
        }
        if itemX >= spacers.privacySpacerX && spacers.privacySpacerX > 0 {
            return .privacySafe
        }
        if itemX >= spacers.mainToggleX {
            return .visible
        }
        if !isCollapsed {
            if itemX < spacers.alwaysHiddenX {
                return .alwaysHidden
            }
            return .hidden
        }
        // When collapsed, items left of mainToggleX are hidden or alwaysHidden; consult snapshot cache first.
        if let cached = zoneSnapshotCache[stableID], cached == .alwaysHidden || cached == .hidden {
            return cached
        }
        return itemX < spacers.alwaysHiddenX ? .alwaysHidden : .hidden
    }

    private static func isSystemBundle(_ bundleID: String?) -> Bool {
        guard let bundleID else { return false }
        return bundleID.hasPrefix("com.apple.")
    }

    private static func makeStableID(
        bundleID: String?,
        appName: String,
        axIdentifier: String?,
        index: Int
    ) -> String {
        let base = bundleID ?? appName
        if let axIdentifier, !axIdentifier.isEmpty {
            return "\(base)::\(axIdentifier)"
        }
        return "\(base)::\(index)"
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
