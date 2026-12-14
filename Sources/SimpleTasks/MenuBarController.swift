import AppKit

/// Menu bar icon and its menu (ui-design.md §9).
@MainActor
final class MenuBarController: NSObject, NSMenuDelegate {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let strip: StripController
    private let hotkey: HotkeyService
    private let recorder: ShortcutRecorder

    init(strip: StripController, hotkey: HotkeyService, recorder: ShortcutRecorder) {
        self.strip = strip
        self.hotkey = hotkey
        self.recorder = recorder
        super.init()
        statusItem.button?.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "SimpleTasks")
        let menu = NSMenu()
        menu.delegate = self
        statusItem.menu = menu
    }

    /// Rebuilt each time it opens, so it always reflects the current state.
    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()

        if strip.isHidden {
            menu.addItem(item("Show Now", #selector(showNow)))
        } else {
            menu.addItem(item("Hide for an Hour", #selector(hideForAnHour)))
        }
        menu.addItem(.separator())

        let current = NSMenuItem(title: "New Card Shortcut: \(hotkey.shortcut.label)", action: nil, keyEquivalent: "")
        current.isEnabled = false
        menu.addItem(current)
        menu.addItem(item("Change Shortcut…", #selector(changeShortcut)))

        let login = item("Launch at Login", #selector(toggleLogin))
        login.state = LoginItem.isEnabled ? .on : .off
        if !LoginItem.isAvailable {
            login.action = nil // only works when running as SimpleTasks.app
            login.toolTip = "Available when SimpleTasks runs as an app"
        }
        menu.addItem(login)
        menu.addItem(.separator())

        menu.addItem(item("Quit SimpleTasks", #selector(quit)))
    }

    private func item(_ title: String, _ action: Selector) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = self
        return item
    }

    @objc private func showNow() { strip.show() }
    @objc private func hideForAnHour() { strip.hideForAnHour() }
    @objc private func toggleLogin() { LoginItem.setEnabled(!LoginItem.isEnabled) }
    @objc private func quit() { NSApp.terminate(nil) }

    @objc private func changeShortcut() {
        guard let button = statusItem.button else { return }
        // Let the menu finish closing before the popover opens.
        DispatchQueue.main.async { [weak self] in self?.recorder.open(from: button) }
    }
}
