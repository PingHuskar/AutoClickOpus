import AppKit
import Carbon.HIToolbox

struct Shortcut: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt   // NSEvent.ModifierFlags raw value (device-independent subset)
    var keyLabel: String

    static let defaultToggle = Shortcut(
        keyCode: UInt32(kVK_ANSI_K),
        modifiers: NSEvent.ModifierFlags([.command, .option]).rawValue,
        keyLabel: "K"
    )

    static let relevantModifiers: NSEvent.ModifierFlags = [.command, .option, .control, .shift]

    init(keyCode: UInt32, modifiers: UInt, keyLabel: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.keyLabel = keyLabel
    }

    init(event: NSEvent) {
        keyCode = UInt32(event.keyCode)
        modifiers = event.modifierFlags.intersection(Self.relevantModifiers).rawValue
        keyLabel = Self.label(for: event.keyCode) ?? (event.charactersIgnoringModifiers ?? "?").uppercased()
    }

    var flags: NSEvent.ModifierFlags { NSEvent.ModifierFlags(rawValue: modifiers) }

    var modifierSymbols: String {
        var s = ""
        if flags.contains(.control) { s += "⌃" }
        if flags.contains(.option) { s += "⌥" }
        if flags.contains(.shift) { s += "⇧" }
        if flags.contains(.command) { s += "⌘" }
        return s
    }

    var display: String { modifierSymbols + keyLabel }

    var carbonModifiers: UInt32 {
        var m: UInt32 = 0
        if flags.contains(.command) { m |= UInt32(cmdKey) }
        if flags.contains(.option) { m |= UInt32(optionKey) }
        if flags.contains(.control) { m |= UInt32(controlKey) }
        if flags.contains(.shift) { m |= UInt32(shiftKey) }
        return m
    }

    static func isFunctionKey(_ code: UInt16) -> Bool {
        functionKeys.keys.contains(Int(code))
    }

    private static let functionKeys: [Int: String] = [
        kVK_F1: "F1", kVK_F2: "F2", kVK_F3: "F3", kVK_F4: "F4", kVK_F5: "F5", kVK_F6: "F6",
        kVK_F7: "F7", kVK_F8: "F8", kVK_F9: "F9", kVK_F10: "F10", kVK_F11: "F11", kVK_F12: "F12",
        kVK_F13: "F13", kVK_F14: "F14", kVK_F15: "F15", kVK_F16: "F16", kVK_F17: "F17",
        kVK_F18: "F18", kVK_F19: "F19", kVK_F20: "F20",
    ]

    private static func label(for code: UInt16) -> String? {
        if let f = functionKeys[Int(code)] { return f }
        switch Int(code) {
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Escape: return "⎋"
        case kVK_Delete: return "⌫"
        case kVK_ForwardDelete: return "⌦"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_Home: return "↖"
        case kVK_End: return "↘"
        case kVK_PageUp: return "⇞"
        case kVK_PageDown: return "⇟"
        default: return nil
        }
    }
}

/// System-wide hotkey via Carbon — works while other apps are focused and needs no Input Monitoring permission.
final class HotKeyCenter {
    static let shared = HotKeyCenter()

    var onTrigger: (() -> Void)?

    private var ref: EventHotKeyRef?
    private var handlerInstalled = false
    private var current: Shortcut?
    private var suspended = false

    func register(_ shortcut: Shortcut?) {
        current = shortcut
        apply()
    }

    /// Temporarily release the hotkey (e.g. while recording a new one).
    func suspend() { suspended = true; apply() }
    func resume() { suspended = false; apply() }

    private func apply() {
        if let ref { UnregisterEventHotKey(ref) }
        ref = nil
        guard let shortcut = current, !suspended else { return }
        installHandlerIfNeeded()
        let id = EventHotKeyID(signature: OSType(0x4143_4C4B), id: 1) // 'ACLK'
        RegisterEventHotKey(shortcut.keyCode, shortcut.carbonModifiers, id, GetApplicationEventTarget(), 0, &ref)
    }

    private func installHandlerIfNeeded() {
        guard !handlerInstalled else { return }
        handlerInstalled = true
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, _, _ in
            DispatchQueue.main.async { HotKeyCenter.shared.onTrigger?() }
            return noErr
        }, 1, &spec, nil, nil)
    }
}
