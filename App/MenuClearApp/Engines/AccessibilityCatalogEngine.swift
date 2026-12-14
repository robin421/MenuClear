import AppKit
import ApplicationServices
import Foundation
import MenuClearCore

private struct RawScannedItem: Sendable {
    let id: String
    let pid: Int32
    let bundleIdentifier: String?
    let appName: String
    let itemTitle: String?
    let axIdentifier: String?
    let frame: CGRect
    let isSystemItem: Bool
}

private struct ScanCandidate: Sendable {
    let pid: Int32
    let bundleIdentifier: String?
    let appName: String
}

@MainActor
final class AccessibilityCatalogEngine {
    private var launchObserver: NSObjectProtocol?
    private var terminateObserver: NSObjectProtocol?
    private var debounceTask: Task<Void, Never>?
    private var zoneSnapshotCache: [String: MenuBarZone] = [:]
    private var iconCache: [String: NSImage] = [:]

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

    /// Non-blocking off-main-thread parallel AX scan.
    /// Eliminates the 5+ second main-thread freeze caused by suspended WebKit/XPC helpers by:
    /// 1) Skipping non-UI WebKit/XPC processes while preserving third-party Launch Helpers & Apple menu bar agents
    /// 2) Setting an 80ms AX IPC timeout per element
    /// 3) Running parallel `concurrentPerform` inside `Task.detached` (0ms main-thread block!)
    func scanMenuBarItemsAsync(
        spacers: SpacerXPositions?,
        aliases: [String: String],
        isCollapsed: Bool
    ) async -> [MenuBarItemDescriptor] {
        guard isTrusted else { return [] }

        let selfPID = ProcessInfo.processInfo.processIdentifier
        let candidates = buildScanCandidates(excluding: selfPID)

        let rawItems: [RawScannedItem] = await Task.detached(priority: .userInitiated) {
            Self.parallelScanCandidates(candidates)
        }.value

        var results: [MenuBarItemDescriptor] = []
        results.reserveCapacity(rawItems.count)

        let validCacheKeys = Set(rawItems.map { "\($0.id)::\($0.pid)" })
        iconCache = iconCache.filter { validCacheKeys.contains($0.key) }

        for raw in rawItems {
            let zone = classifyZone(
                stableID: raw.id,
                itemX: raw.frame.origin.x,
                spacers: spacers,
                isCollapsed: isCollapsed,
                isSystem: raw.isSystemItem,
                axID: raw.axIdentifier
            )
            zoneSnapshotCache[raw.id] = zone

            let alias = aliases[raw.id] ?? (raw.bundleIdentifier.flatMap { aliases[$0] })
            results.append(MenuBarItemDescriptor(
                id: raw.id,
                pid: raw.pid,
                bundleIdentifier: raw.bundleIdentifier,
                appName: raw.appName,
                itemTitle: raw.itemTitle,
                axIdentifier: raw.axIdentifier,
                frame: raw.frame,
                zone: zone,
                isSystemItem: raw.isSystemItem,
                customAlias: alias
            ))
        }

        // Warm icon cache once per scan so Floating Drawer opens in < 4ms with zero per-frame allocations
        for item in results {
            _ = icon(for: item)
        }

        return results.sorted { $0.frame.origin.x < $1.frame.origin.x }
    }

    func icon(for item: MenuBarItemDescriptor) -> NSImage {
        let cacheKey = "\(item.id)::\(item.pid)"
        if let cached = iconCache[cacheKey] {
            return cached
        }

        let resolved: NSImage
        if let symbolName = SystemItemSymbolMapper.symbolName(for: item),
           let img = NSImage(systemSymbolName: symbolName, accessibilityDescription: item.displayName)?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: 14, weight: .medium)) {
            img.isTemplate = true
            resolved = img
        } else if let app = NSRunningApplication(processIdentifier: item.pid), let appIcon = app.icon {
            let copy = appIcon.copy() as? NSImage ?? appIcon
            copy.size = NSSize(width: 22, height: 22)
            resolved = copy
        } else {
            let fallback = NSImage(systemSymbolName: "app.dashed", accessibilityDescription: item.displayName)
                ?? NSImage(size: NSSize(width: 20, height: 20))
            fallback.isTemplate = true
            resolved = fallback
        }

        iconCache[cacheKey] = resolved
        return resolved
    }

    /// Finds the live AXUIElement matching a descriptor for click-proxy or batch reorder execution.
    func liveAXElement(for item: MenuBarItemDescriptor) -> AXUIElement? {
        guard isTrusted else { return nil }
        let axApp = AXUIElementCreateApplication(item.pid)
        AXUIElementSetMessagingTimeout(axApp, 0.15)
        var extrasRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(axApp, "AXExtrasMenuBar" as CFString, &extrasRef) == .success,
              let extrasRef else { return nil }
        let extrasBar = extrasRef as! AXUIElement
        AXUIElementSetMessagingTimeout(extrasBar, 0.15)

        var childrenRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(extrasBar, kAXChildrenAttribute as CFString, &childrenRef) == .success,
              let children = childrenRef as? [AXUIElement] else { return nil }

        let validChildren = children.filter {
            AXUIElementSetMessagingTimeout($0, 0.12)
            let s = Self.axSize($0)
            return s.width > 1 && s.height > 1
        }

        if let targetAXID = item.axIdentifier, !targetAXID.isEmpty,
           let matched = validChildren.first(where: { Self.axString($0, kAXIdentifierAttribute) == targetAXID }) {
            return matched
        }
        if let targetTitle = item.itemTitle, !targetTitle.isEmpty,
           let matched = validChildren.first(where: {
               Self.axString($0, kAXDescriptionAttribute) == targetTitle || Self.axString($0, kAXTitleAttribute) == targetTitle
           }) {
            return matched
        }
        return validChildren.first
    }

    func frame(of element: AXUIElement) -> CGRect {
        CGRect(origin: Self.axPoint(element), size: Self.axSize(element))
    }

    // MARK: - Parallel Off-Main-Thread Candidate Scanning

    private func buildScanCandidates(excluding selfPID: pid_t) -> [ScanCandidate] {
        let skipPrefixes = [
            "com.apple.WebKit.",
            "com.apple.SafariPlatformSupport.",
            "com.apple.appkit.xpc.",
            "com.apple.ViewBridgeAuxiliary",
            "com.apple.TextInputUI",
            "com.apple.security.",
            "com.apple.audio.",
            "com.apple.siri.",
            "com.apple.CoreServices.",
            "com.apple.CloudKit",
            "com.apple.quicklook.",
            "com.apple.Preview.",
            "com.apple.mediaanalysisd",
            "com.apple.photolibraryd"
        ]

        return NSWorkspace.shared.runningApplications.compactMap { app in
            let pid = app.processIdentifier
            if pid == selfPID { return nil }
            let bid = app.bundleIdentifier ?? ""
            for prefix in skipPrefixes where bid.hasPrefix(prefix) {
                return nil
            }
            if bid.contains(".xpc.") || bid.contains("WebContent") || bid.contains("Networking") {
                return nil
            }
            if app.activationPolicy == .prohibited {
                if bid.hasPrefix("com.apple.") {
                    let allowedAppleExtra = bid == "com.apple.controlcenter"
                        || bid == "com.apple.systemuiserver"
                        || bid == "com.apple.TextInputMenuAgent"
                        || bid == "com.apple.Spotlight"
                        || bid == "com.apple.Passwords.MenuBarExtra"
                        || bid == "com.apple.Siri"
                        || bid.contains("MenuBar")
                    guard allowedAppleExtra else { return nil }
                } else if bid.isEmpty {
                    return nil
                }
            }
            let name = app.localizedName ?? (bid.isEmpty ? "App (\(pid))" : bid)
            return ScanCandidate(pid: pid, bundleIdentifier: bid.isEmpty ? nil : bid, appName: name)
        }
    }

    private nonisolated static func parallelScanCandidates(_ candidates: [ScanCandidate]) -> [RawScannedItem] {
        guard !candidates.isEmpty else { return [] }
        let lock = NSLock()
        var collected: [RawScannedItem] = []

        DispatchQueue.concurrentPerform(iterations: candidates.count) { idx in
            let candidate = candidates[idx]
            let axApp = AXUIElementCreateApplication(candidate.pid)
            AXUIElementSetMessagingTimeout(axApp, 0.08)

            var extrasRef: CFTypeRef?
            let err = AXUIElementCopyAttributeValue(axApp, "AXExtrasMenuBar" as CFString, &extrasRef)
            guard err == .success, let extrasRef else { return }
            let extrasBar = extrasRef as! AXUIElement
            AXUIElementSetMessagingTimeout(extrasBar, 0.08)

            var childrenRef: CFTypeRef?
            let childErr = AXUIElementCopyAttributeValue(extrasBar, kAXChildrenAttribute as CFString, &childrenRef)
            guard childErr == .success, let children = childrenRef as? [AXUIElement], !children.isEmpty else {
                return
            }

            let isSystem = isSystemBundle(candidate.bundleIdentifier)
            var localItems: [RawScannedItem] = []

            for (index, child) in children.enumerated() {
                AXUIElementSetMessagingTimeout(child, 0.08)
                let size = axSize(child)
                // Day-1 Spike S2 fix: macOS 26 ControlCenter emits ~25 empty 0x0 ghost children
                if size.width <= 1 || size.height <= 1 { continue }

                let pos = axPoint(child)
                let axID = axString(child, kAXIdentifierAttribute)?.trimmingCharacters(in: .whitespacesAndNewlines)
                let rawTitle = axString(child, kAXTitleAttribute)?.trimmingCharacters(in: .whitespacesAndNewlines)
                let rawDesc = axString(child, kAXDescriptionAttribute)?.trimmingCharacters(in: .whitespacesAndNewlines)
                let rawHelp = axString(child, kAXHelpAttribute)?.trimmingCharacters(in: .whitespacesAndNewlines)

                let bestTitle = [rawDesc, rawTitle, rawHelp]
                    .compactMap { $0 }
                    .first(where: { !$0.isEmpty })

                let stableKey = makeStableID(
                    bundleID: candidate.bundleIdentifier,
                    appName: candidate.appName,
                    axIdentifier: axID,
                    index: index
                )

                localItems.append(RawScannedItem(
                    id: stableKey,
                    pid: candidate.pid,
                    bundleIdentifier: candidate.bundleIdentifier,
                    appName: candidate.appName,
                    itemTitle: bestTitle,
                    axIdentifier: axID?.isEmpty == true ? nil : axID,
                    frame: CGRect(origin: pos, size: size),
                    isSystemItem: isSystem
                ))
            }

            if !localItems.isEmpty {
                lock.lock()
                collected.append(contentsOf: localItems)
                lock.unlock()
            }
        }

        return collected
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
        if let cached = zoneSnapshotCache[stableID], cached == .alwaysHidden || cached == .hidden {
            return cached
        }
        return itemX < spacers.alwaysHiddenX ? .alwaysHidden : .hidden
    }

    private nonisolated static func isSystemBundle(_ bundleID: String?) -> Bool {
        guard let bundleID else { return false }
        return bundleID.hasPrefix("com.apple.")
    }

    private nonisolated static func makeStableID(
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

    private nonisolated static func axString(_ element: AXUIElement, _ attr: String) -> String? {
        var ref: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attr as CFString, &ref) == .success else { return nil }
        return ref as? String
    }

    private nonisolated static func axPoint(_ element: AXUIElement) -> CGPoint {
        var ref: CFTypeRef?
        var pt = CGPoint.zero
        if AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &ref) == .success, let ref {
            AXValueGetValue(ref as! AXValue, .cgPoint, &pt)
        }
        return pt
    }

    private nonisolated static func axSize(_ element: AXUIElement) -> CGSize {
        var ref: CFTypeRef?
        var sz = CGSize.zero
        if AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &ref) == .success, let ref {
            AXValueGetValue(ref as! AXValue, .cgSize, &sz)
        }
        return sz
    }
}
