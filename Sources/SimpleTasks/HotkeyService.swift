import AppKit
import Carbon.HIToolbox

/// The new-card shortcut, as Carbon key code + modifiers, with a label for display.
struct Shortcut: Codable, Equatable {
    var keyCode: UInt32
    var modifiers: UInt32
    var label: String

    static let optionSpace = Shortcut(keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey), label: "⌥Space")

    /// A shortcut from a key press, or nil if it has none of ⌘ ⌥ ⌃
    /// (a bare key would fire while typing everywhere).
    init?(event: NSEvent) {
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        guard !flags.isDisjoint(with: [.command, .option, .control]) else { return nil }
        var carbon: UInt32 = 0
        var label = ""
        if flags.contains(.control) { carbon |= UInt32(controlKey); label += "⌃" }
        if flags.contains(.option) { carbon |= UInt32(optionKey); label += "⌥" }
        if flags.contains(.shift) { carbon |= UInt32(shiftKey); label += "⇧" }
        if flags.contains(.command) { carbon |= UInt32(cmdKey); label += "⌘" }
        self.init(keyCode: UInt32(event.keyCode), modifiers: carbon, label: label + Self.keyName(event))
    }

    init(keyCode: UInt32, modifiers: UInt32, label: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.label = label
    }

    private static func keyName(_ event: NSEvent) -> String {
        switch Int(event.keyCode) {
        case kVK_Space: "Space"
        case kVK_Return: "↩"
        case kVK_Tab: "⇥"
        case kVK_Delete: "⌫"
        case kVK_Escape: "⎋"
        case kVK_LeftArrow: "←"
        case kVK_RightArrow: "→"
        case kVK_UpArrow: "↑"
        case kVK_DownArrow: "↓"
        default:
            // Key without modifiers (⌥ would turn "n" into "˜").
            (event.charactersIgnoringModifiers ?? "?").uppercased()
        }
    }
}

/// Global new-card shortcut via Carbon `RegisterEventHotKey`. No Accessibility permission needed.
/// Changeable from the menu bar and remembered across launches (decision #27).
@MainActor
final class HotkeyService {
    private(set) var shortcut: Shortcut
    /// While recording a new shortcut, presses of the current one are ignored.
    var isPaused = false

    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private var nextID: UInt32 = 1
    private let onPress: () -> Void
    private let defaultsKey = "newCardShortcut"

    init(onPress: @escaping () -> Void) {
        self.onPress = onPress
        self.shortcut = .optionSpace
        installHandler()

        let saved = UserDefaults.standard.data(forKey: defaultsKey)
            .flatMap { try? JSONDecoder().decode(Shortcut.self, from: $0) }
        if let saved, change(to: saved) { return }
        if !change(to: .optionSpace) {
            NSLog("SimpleTasks: couldn't register ⌥Space. Is another app using it?")
        }
    }

    /// Switch to a new shortcut. The old one stays active if the new one can't be registered.
    @discardableResult
    func change(to new: Shortcut) -> Bool {
        if new == shortcut, hotKeyRef != nil { return true }
        var ref: EventHotKeyRef?
        nextID += 1
        let id = EventHotKeyID(signature: OSType(0x5354_534B) /* 'STSK' */, id: nextID)
        guard RegisterEventHotKey(new.keyCode, new.modifiers, id, GetApplicationEventTarget(), 0, &ref) == noErr,
              let ref else { return false }
        if let old = hotKeyRef { UnregisterEventHotKey(old) }
        hotKeyRef = ref
        shortcut = new
        if let data = try? JSONEncoder().encode(new) {
            UserDefaults.standard.set(data, forKey: defaultsKey)
        }
        return true
    }

    private func installHandler() {
        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData in
                guard let userData else { return noErr }
                // Carbon delivers application events on the main thread.
                MainActor.assumeIsolated {
                    let service = Unmanaged<HotkeyService>.fromOpaque(userData).takeUnretainedValue()
                    if !service.isPaused { service.onPress() }
                }
                return noErr
            },
            1, &eventType, selfPtr, &handlerRef
        )
    }
}
