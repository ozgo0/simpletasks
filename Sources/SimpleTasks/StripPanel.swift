import AppKit
import SwiftUI

/// The app's only window (system-architecture.md → StripPanel).
final class StripPanel: NSPanel {
    init() {
        super.init(
            contentRect: NSRect(x: 0, y: 0, width: 420, height: 40),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        level = .statusBar
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        isMovable = false
        isFloatingPanel = true
        // Clicking the checkbox or + must not take the keyboard from your app;
        // only the draft text field makes the panel key.
        becomesKeyOnlyIfNeeded = true
    }

    // Borderless panels can't become key by default; drafts need typing.
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    var onUndo: (() -> Void)?
    var onRedo: (() -> Void)?
    var onEscape: (() -> Void)?

    /// ⌘Z / ⇧⌘Z undo task changes while the strip has the keyboard. The app has no menu bar
    /// (it's a background utility), so the window handles these shortcuts itself.
    /// While you're typing text in a field, ⌘Z is left to the field.
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let key = event.charactersIgnoringModifiers?.lowercased()

        // Card undo/redo, unless you're typing in a field with text in it.
        if key == "z", !isEditingText {
            if flags == [.command] { onUndo?(); return true }
            if flags == [.command, .shift] { onRedo?(); return true }
        }

        // Text editing shortcuts. Normally the Edit menu provides these; this app has no menu bar.
        if firstResponder is NSTextView {
            let action: Selector? = switch (key, flags) {
            case ("x", [.command]): #selector(NSText.cut(_:))
            case ("c", [.command]): #selector(NSText.copy(_:))
            case ("v", [.command]): #selector(NSText.paste(_:))
            case ("a", [.command]): #selector(NSText.selectAll(_:))
            case ("z", [.command]): Selector(("undo:"))
            case ("z", [.command, .shift]): Selector(("redo:"))
            default: nil
            }
            if let action, NSApp.sendAction(action, to: nil, from: self) { return true }
        }
        return super.performKeyEquivalent(with: event)
    }

    /// Esc is caught here, before any view sees it, so it works the same whether a card,
    /// a tab or the new-card field was clicked last (decision #41).
    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown, event.keyCode == 53, // Esc
           event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty {
            onEscape?()
            return
        }
        super.sendEvent(event)
    }

    private var isEditingText: Bool {
        guard let editor = firstResponder as? NSTextView else { return false }
        return !editor.string.isEmpty
    }
}

/// Hosting view that reacts to the first click even when the panel isn't key,
/// so the checkbox and + work in one click while you're in another app.
final class FirstMouseHostingView<Content: View>: NSHostingView<Content> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
