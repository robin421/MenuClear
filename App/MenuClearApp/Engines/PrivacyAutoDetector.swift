import AppKit
import CoreGraphics
import Foundation

@MainActor
final class PrivacyAutoDetector {
    private var mirrorEnabled = false
    private var appsEnabled = false
    private var watchedBundleIDs: Set<String> = []

    private var launchObserver: NSObjectProtocol?
    private var terminateObserver: NSObjectProtocol?
    private var displayCallbackRegistered = false
    private var lastAutoActive = false

    var onAutoPrivacyChanged: ((Bool) -> Void)?

    func configure(
        mirrorAutoClear: Bool,
        appsAutoClear: Bool,
        watchedBundleIDs: Set<String>
    ) {
        self.mirrorEnabled = mirrorAutoClear
        self.appsEnabled = appsAutoClear
        self.watchedBundleIDs = watchedBundleIDs

        if mirrorAutoClear || appsAutoClear {
            start()
            evaluateNow()
        } else {
            stop()
            if lastAutoActive {
                lastAutoActive = false
                onAutoPrivacyChanged?(false)
            }
        }
    }

    func start() {
        if appsEnabled && launchObserver == nil {
            let center = NSWorkspace.shared.notificationCenter
            launchObserver = center.addObserver(
                forName: NSWorkspace.didLaunchApplicationNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in self?.evaluateNow() }
            }
            terminateObserver = center.addObserver(
                forName: NSWorkspace.didTerminateApplicationNotification,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                Task { @MainActor [weak self] in self?.evaluateNow() }
            }
        }

        if mirrorEnabled && !displayCallbackRegistered {
            let pointer = Unmanaged.passUnretained(self).toOpaque()
            CGDisplayRegisterReconfigurationCallback(displayReconfigCallback, pointer)
            displayCallbackRegistered = true
        }
    }

    func stop() {
        let center = NSWorkspace.shared.notificationCenter
        if let l = launchObserver { center.removeObserver(l); launchObserver = nil }
        if let t = terminateObserver { center.removeObserver(t); terminateObserver = nil }
        if displayCallbackRegistered {
            let pointer = Unmanaged.passUnretained(self).toOpaque()
            CGDisplayRemoveReconfigurationCallback(displayReconfigCallback, pointer)
            displayCallbackRegistered = false
        }
    }

    func evaluateNow() {
        let mirrorActive = mirrorEnabled && isAnyDisplayMirrored()
        let meetingAppActive = appsEnabled && isWatchedAppRunning()
        let shouldClear = mirrorActive || meetingAppActive

        if shouldClear != lastAutoActive {
            lastAutoActive = shouldClear
            onAutoPrivacyChanged?(shouldClear)
        }
    }

    private func isAnyDisplayMirrored() -> Bool {
        var displayCount: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &displayCount)
        guard displayCount > 0 else { return false }
        var displays = [CGDirectDisplayID](repeating: 0, count: Int(displayCount))
        CGGetActiveDisplayList(displayCount, &displays, &displayCount)
        return displays.contains { CGDisplayIsInMirrorSet($0) != 0 }
    }

    private func isWatchedAppRunning() -> Bool {
        guard !watchedBundleIDs.isEmpty else { return false }
        return NSWorkspace.shared.runningApplications.contains { app in
            guard let id = app.bundleIdentifier else { return false }
            return watchedBundleIDs.contains(id) && !app.isTerminated
        }
    }
}

private let displayReconfigCallback: CGDisplayReconfigurationCallBack = { _, flags, userInfo in
    guard let userInfo else { return }
    if flags.contains(.beginConfigurationFlag) { return }
    let detector = Unmanaged<PrivacyAutoDetector>.fromOpaque(userInfo).takeUnretainedValue()
    Task { @MainActor in
        detector.evaluateNow()
    }
}
