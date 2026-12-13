import Carbon
import Foundation

/// Zero-dependency native macOS global hotkey service using Apple's Carbon RegisterEventHotKey.
/// Works without Accessibility or Input Monitoring permissions on macOS 15 & macOS 26.
@MainActor
final class GlobalHotKeyService {
    enum Action: UInt32, CaseIterable {
        case commandPalette = 1 // Default: ⌘⇧M
        case privacyClear = 2   // Default: ⌘⇧P
    }

    struct Shortcut: Equatable, Codable, Sendable {
        let keyCode: UInt32
        let carbonModifiers: UInt32
        let displayString: String

        static let defaultSearch = Shortcut(
            keyCode: UInt32(kVK_ANSI_M),
            carbonModifiers: UInt32(cmdKey | shiftKey),
            displayString: "⌘⇧M"
        )
        static let defaultPrivacy = Shortcut(
            keyCode: UInt32(kVK_ANSI_P),
            carbonModifiers: UInt32(cmdKey | shiftKey),
            displayString: "⌘⇧P"
        )
    }

    private static let signature: OSType = 0x4D434C52 // 'MCLR'
    private var hotKeyRefs: [Action: EventHotKeyRef] = [:]
    private var eventHandlerRef: EventHandlerRef?
    private var handlers: [Action: () -> Void] = [:]

    func register(action: Action, shortcut: Shortcut, handler: @escaping () -> Void) {
        installHandlerIfNeeded()
        unregister(action: action)
        handlers[action] = handler

        var hotKeyRef: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: Self.signature, id: action.rawValue)
        let status = RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        if status == noErr, let hotKeyRef {
            hotKeyRefs[action] = hotKeyRef
        }
    }

    func unregister(action: Action) {
        if let ref = hotKeyRefs.removeValue(forKey: action) {
            UnregisterEventHotKey(ref)
        }
    }

    func unregisterAll() {
        for action in Action.allCases {
            unregister(action: action)
        }
        if let handler = eventHandlerRef {
            RemoveEventHandler(handler)
            eventHandlerRef = nil
        }
    }

    private func installHandlerIfNeeded() {
        guard eventHandlerRef == nil else { return }
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let selfPointer = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData -> OSStatus in
                guard let event, let userData else { return OSStatus(eventNotHandledErr) }
                var hotKeyID = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard status == noErr, hotKeyID.signature == GlobalHotKeyService.signature else {
                    return OSStatus(eventNotHandledErr)
                }
                let service = Unmanaged<GlobalHotKeyService>.fromOpaque(userData).takeUnretainedValue()
                let actionID = hotKeyID.id
                Task { @MainActor in
                    if let action = Action(rawValue: actionID) {
                        service.handlers[action]?()
                    }
                }
                return noErr
            },
            1,
            &eventType,
            selfPointer,
            &eventHandlerRef
        )
    }
}
