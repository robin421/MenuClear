import CoreGraphics
import Testing
@testable import MenuClearCore

@Suite("StatusBarStateMachine")
struct StatusBarStateMachineTests {

    @Test func testDefaultCollapsedSpacerWidthsUseTahoeSafePushWidth() {
        let machine = StatusBarStateMachine(maxDisplayWidth: 1512)
        let layout = machine.currentLayout

        #expect(machine.state == .collapsed)
        // Tahoe Spike S1 ruling: safe push width = min(max(1512 + 400, 1800), 3600) = 1912
        #expect(layout.hiddenWidth == 1912)
        #expect(layout.alwaysHiddenWidth == 1912)
        #expect(layout.privacyWidth == 1)
        #expect(layout.privacyExitDotWidth == 1)
        #expect(layout.lockHoverTriggers == false)
    }

    @Test func testPushWidthClampsSafelyBelowTahoe5000Cliff() {
        let ultraWide = StatusBarStateMachine(maxDisplayWidth: 6016)
        #expect(ultraWide.currentLayout.hiddenWidth == 3600)

        let compact = StatusBarStateMachine(maxDisplayWidth: 1280)
        #expect(compact.currentLayout.hiddenWidth == 1800)
    }

    @Test func testToggleUsesFloatingBarWhenProAndAccessibilityGranted() {
        var machine = StatusBarStateMachine(maxDisplayWidth: 1512)
        let result = machine.transition(.toggleRequested(
            preferFloating: true,
            isFloatingUnlocked: true,
            hasAccessibility: true
        ))

        #expect(result.state == .expandedFloating)
        #expect(result.layout.hiddenWidth == 1912)
        #expect(result.layout.alwaysHiddenWidth == 1912)
        #expect(result.downgradedDueToMissingAccessibility == false)
    }

    // Review Focus #2: Mid-session Accessibility revocation degrades smoothly to Tier 0 inline
    @Test func testGracefulDowngradeWhenAccessibilityRevoked() {
        var machine = StatusBarStateMachine(maxDisplayWidth: 1512)
        _ = machine.transition(.toggleRequested(
            preferFloating: true,
            isFloatingUnlocked: true,
            hasAccessibility: true
        ))
        #expect(machine.state == .expandedFloating)

        let revoked = machine.transition(.accessibilityRevoked)
        #expect(revoked.state == .expandedInline)
        #expect(revoked.layout.hiddenWidth == 18)
        #expect(revoked.downgradedDueToMissingAccessibility == true)

        // Subsequent toggle request without AX stays smoothly on inline
        _ = machine.transition(.collapseRequested)
        let next = machine.transition(.toggleRequested(
            preferFloating: true,
            isFloatingUnlocked: true,
            hasAccessibility: false
        ))
        #expect(next.state == .expandedInline)
        #expect(next.downgradedDueToMissingAccessibility == true)
    }

    @Test func testPrivacyClearExpandsPrivacySpacerAndLocksHover() {
        var machine = StatusBarStateMachine(maxDisplayWidth: 1512)
        let cleared = machine.transition(.togglePrivacyClear)

        #expect(cleared.state == .privacyCleared)
        #expect(cleared.layout.privacyWidth == 1912)
        #expect(cleared.layout.privacyExitDotWidth == 16)
        #expect(cleared.layout.lockHoverTriggers == true)

        // Hover / toggle while privacy cleared MUST be ignored
        let ignoredHover = machine.transition(.hoverExpandRequested(
            preferFloating: true,
            isFloatingUnlocked: true,
            hasAccessibility: true
        ))
        #expect(ignoredHover.state == .privacyCleared)

        // Toggling privacy clear off restores previous state cleanly
        let restored = machine.transition(.togglePrivacyClear)
        #expect(restored.state == .collapsed)
        #expect(restored.layout.privacyWidth == 1)
        #expect(restored.layout.lockHoverTriggers == false)
    }

    // Review Focus #1: Inverted spacer order detection
    @Test func testDetectsAndRecoversInvertedSpacerOrder() {
        let valid = SpacerXPositions(
            alwaysHiddenX: 200,
            hiddenX: 400,
            mainToggleX: 600,
            privacySpacerX: 900,
            privacyExitX: 940
        )
        #expect(StatusBarStateMachine.validateSpacerOrder(valid) == .valid)

        let invertedAlways = SpacerXPositions(
            alwaysHiddenX: 700,
            hiddenX: 400,
            mainToggleX: 600,
            privacySpacerX: 900,
            privacyExitX: 940
        )
        if case .inverted = StatusBarStateMachine.validateSpacerOrder(invertedAlways) {
            // Expected
        } else {
            Issue.record("Expected inverted order when alwaysHiddenX > mainToggleX")
        }

        let invertedPrivacy = SpacerXPositions(
            alwaysHiddenX: 200,
            hiddenX: 400,
            mainToggleX: 600,
            privacySpacerX: 500,
            privacyExitX: 940
        )
        if case .inverted = StatusBarStateMachine.validateSpacerOrder(invertedPrivacy) {
            // Expected
        } else {
            Issue.record("Expected inverted order when privacySpacerX < mainToggleX")
        }
    }

    @Test func testTerminationStateResetsAllSpacersToZero() {
        var machine = StatusBarStateMachine(maxDisplayWidth: 1512)
        _ = machine.transition(.togglePrivacyClear)
        let terminated = machine.transition(.applicationWillTerminate)

        #expect(terminated.layout.hiddenWidth == 0)
        #expect(terminated.layout.alwaysHiddenWidth == 0)
        #expect(terminated.layout.privacyWidth == 0)
        #expect(terminated.layout.privacyExitDotWidth == 0)
    }

    @Test func testPreferredPositionsPlaceMainToggleRightOfNotchAndPrivacyNearControlCenter() {
        let pos = DividerPlacementPreset.balanced.preferredRightOffsets
        // Right-edge offsets: smaller = further right (closer to Control Center/Clock)
        #expect(pos.privacyExit < pos.privacySpacer)
        #expect(pos.privacySpacer < pos.mainToggle)
        #expect(pos.mainToggle < pos.hiddenSpacer)
        #expect(pos.hiddenSpacer < pos.alwaysHiddenSpacer)
        // Balanced preset keeps mainToggle comfortably right of 14" MacBook Notch (auxR width = 664pt)
        #expect(pos.mainToggle >= 240 && pos.mainToggle <= 420)
        // hiddenSpacer must sit directly adjacent to mainToggle with no stranded gap
        #expect(pos.hiddenSpacer - pos.mainToggle <= 2)
        // alwaysHiddenSpacer must start far left of existing apps so none get trapped in Always-Hidden on launch
        #expect(pos.alwaysHiddenSpacer >= 2000)
    }
}
