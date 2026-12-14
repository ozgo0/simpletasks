import Foundation
import ServiceManagement

/// Launch at login via `SMAppService.mainApp`. Only works when running as SimpleTasks.app,
/// not from `swift run`.
@MainActor
enum LoginItem {
    private static let setUpKey = "loginItemSetUp"

    static var isAvailable: Bool {
        Bundle.main.bundleURL.pathExtension == "app"
    }

    static var isEnabled: Bool {
        isAvailable && SMAppService.mainApp.status == .enabled
    }

    static func setEnabled(_ enabled: Bool) {
        guard isAvailable else { return }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("SimpleTasks: couldn't change launch at login: \(error.localizedDescription)")
        }
    }

    /// On by default: turned on the first time the app runs as SimpleTasks.app (data-model.md → Settings).
    static func enableOnFirstRun() {
        guard isAvailable, !UserDefaults.standard.bool(forKey: setUpKey) else { return }
        setEnabled(true)
        UserDefaults.standard.set(true, forKey: setUpKey)
    }
}
