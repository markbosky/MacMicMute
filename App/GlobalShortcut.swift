import Carbon.HIToolbox

@MainActor
protocol ShortcutRegistration: AnyObject {
    func register() -> Bool
    func unregister()
}

/// Subscribe to one system hot key. No keyboard monitor or event tap.
@MainActor
final class GlobalShortcut: ShortcutRegistration {
    static let label = "⌃⌘M"
    static let identifier = EventHotKeyID(signature: 0x4D4D4D54, id: 1) // MMMT
    private static weak var owner: GlobalShortcut?
    private var registration: EventHotKeyRef?
    private var handler: EventHandlerRef?
    private var down = false
    private let action: () -> Void

    init(action: @escaping () -> Void) {
        self.action = action
    }

    func register() -> Bool {
        guard registration == nil else { return true }
        guard Self.owner == nil else { return false }
        let target = GetApplicationEventTarget()
        var types = [kEventHotKeyPressed, kEventHotKeyReleased].map {
            EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32($0))
        }
        let count = types.count
        let result = InstallEventHandler(target, { _, event, _ in
            guard let event else { return OSStatus(eventNotHandledErr) }
            return MainActor.assumeIsolated {
                guard let shortcut = GlobalShortcut.owner else { return OSStatus(eventNotHandledErr) }
                return shortcut.receive(event)
            }
        }, count, &types, nil, &handler)
        guard result == noErr else { return false }
        guard RegisterEventHotKey(UInt32(kVK_ANSI_M), UInt32(controlKey | cmdKey),
                                  Self.identifier, target, OptionBits(kEventHotKeyExclusive),
                                  &registration) == noErr else {
            unregister()
            return false
        }
        Self.owner = self
        return true
    }

    func receive(_ event: EventRef) -> OSStatus {
        var key = EventHotKeyID()
        let status = GetEventParameter(event, EventParamName(kEventParamDirectObject),
                                       EventParamType(typeEventHotKeyID), nil,
                                       MemoryLayout<EventHotKeyID>.size, nil, &key)
        guard status == noErr, key.signature == Self.identifier.signature,
              key.id == Self.identifier.id else { return OSStatus(eventNotHandledErr) }
        switch Int(GetEventKind(event)) {
        case kEventHotKeyPressed: handle(pressed: true)
        case kEventHotKeyReleased: handle(pressed: false)
        default: return OSStatus(eventNotHandledErr)
        }
        return noErr
    }

    func handle(pressed: Bool) {
        let wasDown = down
        down = pressed
        if pressed && !wasDown { action() }
    }

    func unregister() {
        if Self.owner === self { Self.owner = nil }
        if let registration { UnregisterEventHotKey(registration) }
        if let handler { RemoveEventHandler(handler) }
        registration = nil
        handler = nil
        down = false
    }
}
