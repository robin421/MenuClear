import AppKit
import MenuClearCore

@MainActor
final class StatusBarSpacerEngine: NSObject {
    private var alwaysHiddenSpacer: NSStatusItem?
    private var hiddenSpacer: NSStatusItem?
    private var mainToggleItem: NSStatusItem?
    private var privacySpacer: NSStatusItem?
    private var privacyExitDot: NSStatusItem?

    private var indicatorStyle: IndicatorStyle = .chevron
    private var currentState: BarExpansionState = .collapsed

    var onMainLeftClick: (() -> Void)?
    var onMainOptionClick: (() -> Void)?
    var onMainRightClick: ((NSView) -> Void)?
    var onPrivacyExitClick: (() -> Void)?

    private enum Autosave {
        static let privacyExit = "com.menuclear.item.privacyExit"
        static let privacySpacer = "com.menuclear.item.privacySpacer"
        static let mainToggle = "com.menuclear.item.mainToggle"
        static let hiddenSpacer = "com.menuclear.item.hiddenSpacer"
        static let alwaysHiddenSpacer = "com.menuclear.item.alwaysHiddenSpacer"
    }

    func installIfNeeded(placement: DividerPlacementPreset = .balanced) {
        guard mainToggleItem == nil else { return }
        seedPreferredPositionsIfMissing(placement: placement, force: false)
        let bar = NSStatusBar.system

        // Creation order + seeded Preferred Positions place:
        // [alwaysHiddenSpacer] [hiddenSpacer] [mainToggle (visible right of Notch!)] [Visible apps] [privacySpacer] [privacyExitDot] [ControlCenter/Clock]
        let pExit = bar.statusItem(withLength: 1)
        pExit.autosaveName = Autosave.privacyExit
        configurePrivacyExitButton(pExit, active: false)
        privacyExitDot = pExit

        let pSpacer = bar.statusItem(withLength: 1)
        pSpacer.autosaveName = Autosave.privacySpacer
        configurePassiveSpacer(pSpacer, title: "")
        privacySpacer = pSpacer

        let main = bar.statusItem(withLength: 24)
        main.autosaveName = Autosave.mainToggle
        configureMainToggleButton(main)
        mainToggleItem = main

        let hSpacer = bar.statusItem(withLength: 18)
        hSpacer.autosaveName = Autosave.hiddenSpacer
        configurePassiveSpacer(hSpacer, title: "")
        hiddenSpacer = hSpacer

        let ahSpacer = bar.statusItem(withLength: 18)
        ahSpacer.autosaveName = Autosave.alwaysHiddenSpacer
        configurePassiveSpacer(ahSpacer, title: "")
        alwaysHiddenSpacer = ahSpacer
    }

    private func seedPreferredPositionsIfMissing(placement: DividerPlacementPreset, force: Bool) {
        let d = UserDefaults.standard
        let mainKey = "NSStatusItem Preferred Position \(Autosave.mainToggle)"
        let hiddenKey = "NSStatusItem Preferred Position \(Autosave.hiddenSpacer)"
        let alwaysKey = "NSStatusItem Preferred Position \(Autosave.alwaysHiddenSpacer)"

        // Migrate earlier layout where alwaysHiddenSpacer sat right next to hiddenSpacer (trapping all apps in Always-Hidden)
        let savedHidden = d.double(forKey: hiddenKey)
        let savedAlways = d.double(forKey: alwaysKey)
        let needsAlwaysMigration = !force && d.object(forKey: mainKey) != nil && abs(savedAlways - savedHidden) < 10

        if !force && d.object(forKey: mainKey) != nil && !needsAlwaysMigration {
            return
        }
        let offsets = placement.preferredRightOffsets
        if needsAlwaysMigration {
            d.set(offsets.alwaysHiddenSpacer, forKey: alwaysKey)
            d.synchronize()
            return
        }
        d.set(offsets.privacyExit, forKey: "NSStatusItem Preferred Position \(Autosave.privacyExit)")
        d.set(offsets.privacySpacer, forKey: "NSStatusItem Preferred Position \(Autosave.privacySpacer)")
        d.set(offsets.mainToggle, forKey: mainKey)
        d.set(offsets.hiddenSpacer, forKey: hiddenKey)
        d.set(offsets.alwaysHiddenSpacer, forKey: alwaysKey)
        d.synchronize()
    }

    /// Detects if macOS placed MenuClear's toggle behind or left of a MacBook Notch (invisible to the user).
    func isMainToggleTrappedBehindNotch() -> Bool {
        guard let mainFrame = mainToggleItem?.button?.window?.frame,
              let screen = NSScreen.screens.first(where: { $0.frame.contains(CGPoint(x: mainFrame.midX, y: mainFrame.midY)) }) ?? NSScreen.main,
              let auxRight = screen.auxiliaryTopRightArea else {
            return false
        }
        return mainFrame.origin.x < auxRight.minX
    }

    func applyDividerPlacement(_ placement: DividerPlacementPreset) {
        resetAllForTermination()
        seedPreferredPositionsIfMissing(placement: placement, force: true)
        installIfNeeded(placement: placement)
    }

    func setIndicatorStyle(_ style: IndicatorStyle) {
        indicatorStyle = style
        updateMainToggleVisual()
    }

    /// Applies Tahoe-safe spacer lengths without toggling `isVisible = false` (verified in Day-1 Spike S1).
    func apply(_ layout: SpacerLayout, state: BarExpansionState) {
        installIfNeeded()
        currentState = state

        // Keep every status item isVisible = true so macOS 26 WindowServer commits width reflow reliably.
        alwaysHiddenSpacer?.length = max(layout.alwaysHiddenWidth, 1)
        hiddenSpacer?.length = max(layout.hiddenWidth, 1)
        privacySpacer?.length = max(layout.privacyWidth, 1)
        privacyExitDot?.length = max(layout.privacyExitDotWidth, 1)
        mainToggleItem?.length = state == .privacyCleared ? 1 : 24

        switch state {
        case .reordering:
            configurePassiveSpacer(hiddenSpacer, title: "│")
            configurePassiveSpacer(alwaysHiddenSpacer, title: "││")
        case .expandedInline:
            configurePassiveSpacer(hiddenSpacer, title: "·")
            configurePassiveSpacer(alwaysHiddenSpacer, title: "")
        default:
            configurePassiveSpacer(hiddenSpacer, title: "")
            configurePassiveSpacer(alwaysHiddenSpacer, title: "")
        }

        configurePrivacyExitButton(privacyExitDot, active: state == .privacyCleared)
        updateMainToggleVisual()
    }

    /// Temporarily reveals a hidden zone so ClickProxyOrchestrator can surface an off-screen item.
    func applyEphemeralReveal(includeAlwaysHidden: Bool) {
        hiddenSpacer?.length = 12
        if includeAlwaysHidden {
            alwaysHiddenSpacer?.length = 12
        }
    }

    func resetOrderToDefaults(placement: DividerPlacementPreset = .balanced) {
        applyDividerPlacement(placement)
    }

    func resetAllForTermination() {
        let items = [alwaysHiddenSpacer, hiddenSpacer, mainToggleItem, privacySpacer, privacyExitDot]
        for item in items {
            item?.length = 1
        }
        for item in items {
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

    func anchorScreenAndX() -> (NSScreen, CGFloat)? {
        let mouseLocation = NSEvent.mouseLocation
        let mouseScreen = NSScreen.screens.first(where: { $0.frame.contains(mouseLocation) })
            ?? NSScreen.main
            ?? NSScreen.screens.first
        guard let screen = mouseScreen else { return nil }

        if let mainFrame = mainToggleItem?.button?.window?.frame, screen.frame.contains(CGPoint(x: mainFrame.midX, y: mainFrame.midY)) {
            return (screen, mainFrame.midX)
        }
        return (screen, screen.frame.midX)
    }

    func mainToggleFrame() -> CGRect? {
        mainToggleItem?.button?.window?.frame
    }

    func currentSpacerXPositions() -> SpacerXPositions? {
        guard
            let ahX = alwaysHiddenSpacer?.button?.window?.frame.origin.x,
            let hX = hiddenSpacer?.button?.window?.frame.origin.x,
            let mX = mainToggleItem?.button?.window?.frame.origin.x,
            let pX = privacySpacer?.button?.window?.frame.origin.x,
            let peX = privacyExitDot?.button?.window?.frame.origin.x
        else { return nil }

        return SpacerXPositions(
            alwaysHiddenX: ahX,
            hiddenX: hX,
            mainToggleX: mX,
            privacySpacerX: pX,
            privacyExitX: peX
        )
    }

    // MARK: - Button Configuration & Actions

    private func configureMainToggleButton(_ item: NSStatusItem) {
        guard let button = item.button else { return }
        button.target = self
        button.action = #selector(handleMainToggleClick(_:))
        // Fire immediately on leftMouseDown (matching native macOS Control Center / Wi-Fi popovers)
        // for zero-latency open/close and zero mouseDown-vs-mouseUp race conditions.
        button.sendAction(on: [.leftMouseDown, .rightMouseUp])
        button.toolTip = "MenuClear"
        updateMainToggleVisual()
    }

    private func updateMainToggleVisual() {
        guard let button = mainToggleItem?.button else { return }
        if currentState == .privacyCleared {
            button.image = nil
            button.title = ""
            return
        }

        let symbolName: String
        switch indicatorStyle {
        case .chevron:
            symbolName = (currentState == .expandedInline || currentState == .expandedFloating)
                ? "chevron.down.circle.fill"
                : "square.grid.2x2"
        case .dots:
            symbolName = "ellipsis.circle"
        case .capsule:
            symbolName = currentState == .reordering ? "slider.horizontal.3" : "menubar.dock.rectangle"
        }

        let config = NSImage.SymbolConfiguration(pointSize: 13.5, weight: .medium)
        let image = NSImage(systemSymbolName: symbolName, accessibilityDescription: "MenuClear")?
            .withSymbolConfiguration(config)
        image?.isTemplate = true
        button.image = image
        button.title = ""
        button.alphaValue = currentState == .reordering ? 1.0 : 0.94
    }

    private func configurePassiveSpacer(_ item: NSStatusItem?, title: String) {
        guard let button = item?.button else { return }
        button.image = nil
        button.title = title
        button.isEnabled = false
        button.appearsDisabled = false
        button.alphaValue = title.isEmpty ? 0.0 : 0.55
    }

    private func configurePrivacyExitButton(_ item: NSStatusItem?, active: Bool) {
        guard let button = item?.button else { return }
        button.target = self
        button.action = #selector(handlePrivacyExitClick(_:))
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        if active {
            let config = NSImage.SymbolConfiguration(pointSize: 7, weight: .regular)
            let dot = NSImage(systemSymbolName: "circle.fill", accessibilityDescription: "Exit Privacy Clear")?
                .withSymbolConfiguration(config)
            dot?.isTemplate = true
            button.image = dot
            button.title = ""
            button.alphaValue = 0.22
            button.isEnabled = true
        } else {
            button.image = nil
            button.title = ""
            button.alphaValue = 0.0
            button.isEnabled = false
        }
    }

    @objc private func handleMainToggleClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            onMainLeftClick?()
            return
        }
        if event.type == .rightMouseUp || event.type == .rightMouseDown || event.modifierFlags.contains(.control) {
            onMainRightClick?(sender)
        } else if event.modifierFlags.contains(.option) {
            onMainOptionClick?()
        } else {
            onMainLeftClick?()
        }
    }

    @objc private func handlePrivacyExitClick(_ sender: NSStatusBarButton) {
        onPrivacyExitClick?()
    }
}
