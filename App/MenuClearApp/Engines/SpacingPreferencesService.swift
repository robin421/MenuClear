import CoreFoundation
import Foundation
import MenuClearCore

struct SpacingPreferencesService: Sendable {
    private var spacingKey: CFString { "NSStatusItemSpacing" as CFString }
    private var paddingKey: CFString { "NSStatusItemSelectionPadding" as CFString }

    func currentPreset() -> SpacingPreset {
        let spacing = CFPreferencesCopyAppValue(spacingKey, kCFPreferencesAnyApplication) as? Int
        guard let spacing else { return .systemDefault }
        switch spacing {
        case ...3: return .ultraCompact
        case 4...8: return .compact
        case 9...12: return .comfortable
        default: return .systemDefault
        }
    }

    func apply(_ preset: SpacingPreset) {
        if let spacing = preset.spacingValue, let padding = preset.selectionPaddingValue {
            CFPreferencesSetAppValue(spacingKey, NSNumber(value: spacing), kCFPreferencesAnyApplication)
            CFPreferencesSetAppValue(paddingKey, NSNumber(value: padding), kCFPreferencesAnyApplication)
        } else {
            CFPreferencesSetAppValue(spacingKey, nil, kCFPreferencesAnyApplication)
            CFPreferencesSetAppValue(paddingKey, nil, kCFPreferencesAnyApplication)
        }
        CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
    }

    func resetToSystemDefault() {
        apply(.systemDefault)
    }

    /// Gently restarts ControlCenter so macOS picks up updated NSStatusItemSpacing values.
    /// Caller MUST confirm with user before invoking to avoid interrupting recordings/mirroring.
    func refreshSystemMenuBar() throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        process.arguments = ["ControlCenter"]
        try process.run()
        process.waitUntilExit()
    }
}
