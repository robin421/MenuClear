import AppKit
import SwiftUI

@main
struct MenuClearApplication: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let coordinator = MenuClearCoordinator()
    private let liveCaptureService = OptionalLiveIconCaptureService()
    private var floatingBarController: FloatingBarPanelController?
    private var commandPaletteController: CommandPaletteController?
    private var onboardingController: OnboardingWindowController?
    private var settingsController: SettingsWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        liveCaptureService.isEnabledByUser = coordinator.config.livePixelIconsEnabled

        let floatingBar = FloatingBarPanelController(coordinator: coordinator)
        let palette = CommandPaletteController(coordinator: coordinator)
        let onboarding = OnboardingWindowController(coordinator: coordinator)
        let settings = SettingsWindowController(coordinator: coordinator, liveCaptureService: liveCaptureService)

        self.floatingBarController = floatingBar
        self.commandPaletteController = palette
        self.onboardingController = onboarding
        self.settingsController = settings

        coordinator.triggerMonitor.floatingPanelFrameProvider = { [weak floatingBar] in
            floatingBar?.currentFrame
        }

        coordinator.onShowFloatingBar = { [weak floatingBar] in
            floatingBar?.show()
        }
        coordinator.onHideFloatingBar = { [weak floatingBar] in
            floatingBar?.hide()
        }
        coordinator.onToggleCommandPalette = { [weak palette] in
            palette?.toggle()
        }
        coordinator.onOpenOnboarding = { [weak onboarding] in
            onboarding?.show()
        }
        coordinator.onOpenSettings = { [weak settings] in
            settings?.show()
        }
        coordinator.onShowContextMenu = { [weak self] view in
            self?.presentContextMenu(relativeTo: view)
        }
        coordinator.onRequestLiveIconsCapture = { [weak liveCaptureService] items, displayID, screenFrame in
            guard let liveCaptureService else { return [:] }
            return await liveCaptureService.captureLiveIcons(
                for: items,
                displayID: displayID,
                screenFrame: screenFrame
            )
        }

        coordinator.start()

        // Support automated QA inspection flags (--open-settings / --open-floating / --open-palette)
        let args = CommandLine.arguments
        if args.contains("--open-settings") {
            settings.show()
        }
        if args.contains("--open-floating") {
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(600))
                self.coordinator.toggleBar()
            }
        }
        if args.contains("--open-palette") {
            palette.open()
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        coordinator.shutdownForTermination()
    }

    private func presentContextMenu(relativeTo view: NSView) {
        let menu = NSMenu()

        let searchItem = NSMenuItem(
            title: String(localized: "menu.search"),
            action: #selector(menuOpenSearch),
            keyEquivalent: ""
        )
        searchItem.target = self
        menu.addItem(searchItem)

        let privacyItem = NSMenuItem(
            title: String(localized: "menu.privacy"),
            action: #selector(menuTogglePrivacy),
            keyEquivalent: ""
        )
        privacyItem.target = self
        privacyItem.state = coordinator.expansionState == .privacyCleared ? .on : .off
        menu.addItem(privacyItem)

        let organizeItem = NSMenuItem(
            title: String(localized: "btn.organize"),
            action: #selector(menuToggleOrganize),
            keyEquivalent: ""
        )
        organizeItem.target = self
        organizeItem.state = coordinator.expansionState == .reordering ? .on : .off
        menu.addItem(organizeItem)

        menu.addItem(.separator())

        let settingsItem = NSMenuItem(
            title: String(localized: "menu.settings"),
            action: #selector(menuOpenSettings),
            keyEquivalent: ","
        )
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(
            title: String(localized: "menu.quit"),
            action: #selector(menuQuit),
            keyEquivalent: "q"
        )
        quitItem.target = self
        menu.addItem(quitItem)

        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: view.bounds.height + 4), in: view)
    }

    @objc private func menuOpenSearch() { coordinator.openCommandPalette() }
    @objc private func menuTogglePrivacy() { coordinator.togglePrivacyClear() }
    @objc private func menuToggleOrganize() { coordinator.toggleReordering() }
    @objc private func menuOpenSettings() { settingsController?.show() }
    @objc private func menuQuit() { NSApp.terminate(nil) }
}
