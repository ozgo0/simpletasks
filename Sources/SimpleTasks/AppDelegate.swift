import AppKit
import SimpleTasksCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var store: CardStore!
    private var strip: StripController!
    private var hotkey: HotkeyService!
    private var recorder: ShortcutRecorder!
    private var menuBar: MenuBarController!
    /// Fallback for the return-date check, in case a day-change or wake notification is missed.
    private var returnTimer: Timer?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // One copy only: two strips would stack on top of each other and fight over the shortcut.
        if isAnotherCopyRunning() {
            print("SimpleTasks is already running. Quitting this copy.")
            NSApp.terminate(nil)
            return
        }

        NSApp.setActivationPolicy(.accessory) // no Dock icon (decision #16)

        store = CardStore()
        if case .recoveredFromCorruptFile(let backup) = store.loadResult {
            NSLog("SimpleTasks: tasks.json couldn't be read. Moved it to \(backup.path) and started empty.")
        }

        strip = StripController(store: store)
        strip.returnDueCards()
        watchForReturnDates()
        strip.show()

        hotkey = HotkeyService { [unowned self] in strip.startDraft(atTop: true) }
        strip.model.shortcutLabel = hotkey.shortcut.label

        recorder = ShortcutRecorder(hotkey: hotkey) { [unowned self] shortcut in
            strip.model.shortcutLabel = shortcut.label
        }
        menuBar = MenuBarController(strip: strip, hotkey: hotkey, recorder: recorder)

        LoginItem.enableOnFirstRun()
    }

    /// Return dates happen at the start of the day: check when the day changes, when the Mac wakes,
    /// when the time zone changes, and every 5 minutes (data-model.md → Transitions).
    private func watchForReturnDates() {
        let check: @Sendable (Notification) -> Void = { [weak self] _ in
            MainActor.assumeIsolated { self?.strip.returnDueCards() }
        }
        NotificationCenter.default.addObserver(forName: .NSCalendarDayChanged, object: nil, queue: .main, using: check)
        NotificationCenter.default.addObserver(forName: .NSSystemTimeZoneDidChange, object: nil, queue: .main, using: check)
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main, using: check)
        returnTimer = Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.strip.returnDueCards() }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        store?.flush()
    }

    private func isAnotherCopyRunning() -> Bool {
        let me = NSRunningApplication.current
        return NSWorkspace.shared.runningApplications.contains { app in
            app.processIdentifier != me.processIdentifier
                && app.executableURL?.lastPathComponent == "SimpleTasks"
        }
    }
}
