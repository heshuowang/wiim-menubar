import Carbon
import Foundation

/// Global hotkeys via Carbon's RegisterEventHotKey (no Accessibility permission needed).
final class HotKeys {
    // Hyper = ⌃⌥⇧⌘ (Raycast can map Caps Lock to it). ⌃⌥ is left to window managers.
    static let list: [(String, String)] = [
        ("Hyper P", "Play / pause"),
        ("Hyper ↑ ↓", "Volume up / down"),
        ("Hyper ← →", "Previous / next"),
        ("Hyper M", "Mute"),
        ("Hyper S", "Next speaker"),
        ("Hyper W", "Show album art"),
    ]

    nonisolated(unsafe) private static var handlers: [UInt32: () -> Void] = [:]
    private var refs: [EventHotKeyRef?] = []

    init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(
                event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                nil, MemoryLayout<EventHotKeyID>.size, nil, &id
            )
            let handler = HotKeys.handlers[id.id]
            DispatchQueue.main.async { handler?() }
            return noErr
        }, 1, &spec, nil, nil)
    }

    /// Registers Hyper (⌃⌥⇧⌘) + key.
    func register(_ keyCode: Int, _ action: @escaping () -> Void) {
        let id = UInt32(Self.handlers.count + 1)
        Self.handlers[id] = action
        var ref: EventHotKeyRef?
        RegisterEventHotKey(
            UInt32(keyCode), UInt32(controlKey | optionKey | shiftKey | cmdKey),
            EventHotKeyID(signature: OSType(0x5749_494D), id: id), // 'WIIM'
            GetApplicationEventTarget(), 0, &ref
        )
        refs.append(ref)
    }
}
