import AppKit
import SwiftUI

/// "Change Shortcut…" popover under the menu bar icon (ui-design.md → Change Shortcut).
@MainActor
final class ShortcutRecorder {
    private let hotkey: HotkeyService
    private let onChange: (Shortcut) -> Void
    private let popover = NSPopover()
    private let state = RecorderState()
    private var monitor: Any?

    init(hotkey: HotkeyService, onChange: @escaping (Shortcut) -> Void) {
        self.hotkey = hotkey
        self.onChange = onChange
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(rootView: RecorderView(
            state: state,
            reset: { [unowned self] in record(.optionSpace) },
            cancel: { [unowned self] in close() }
        ))
        NotificationCenter.default.addObserver(forName: NSPopover.didCloseNotification, object: popover, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.stopListening() }
        }
    }

    func open(from button: NSStatusBarButton) {
        state.message = nil
        state.current = hotkey.shortcut.label
        hotkey.isPaused = true
        NSApp.activate() // the popover needs the keyboard to hear the new shortcut
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self else { return event }
            let plainEsc = event.keyCode == 53
                && event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty
            if plainEsc {
                close()
            } else if let shortcut = Shortcut(event: event) {
                record(shortcut)
            } else {
                state.message = "Include ⌘, ⌥ or ⌃"
            }
            return nil // keys go to the recorder, nowhere else
        }
    }

    private func record(_ shortcut: Shortcut) {
        if hotkey.change(to: shortcut) {
            onChange(shortcut)
            close()
        } else {
            state.message = "\(shortcut.label) isn't available"
        }
    }

    private func close() {
        popover.performClose(nil)
        stopListening()
    }

    private func stopListening() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        hotkey.isPaused = false
    }
}

@MainActor
@Observable
final class RecorderState {
    var current = ""
    var message: String?
}

private struct RecorderView: View {
    let state: RecorderState
    let reset: () -> Void
    let cancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("New card shortcut")
                .font(.headline)
            Text(state.message ?? "Press a new shortcut…")
                .foregroundStyle(state.message == nil ? .secondary : Color.red)
                .frame(maxWidth: .infinity, minHeight: 30)
                .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
            Text("Now: \(state.current)")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack {
                Button("Reset to ⌥Space", action: reset)
                Spacer()
                Button("Cancel", action: cancel)
            }
        }
        .padding(14)
        .frame(width: 260)
    }
}
