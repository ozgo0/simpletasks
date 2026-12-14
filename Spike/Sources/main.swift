import AppKit
import Carbon.HIToolbox
import SwiftUI

// MARK: - Logging

func log(_ message: String) {
    let stamp = ISO8601DateFormatter().string(from: Date())
    print("[\(stamp)] \(message)")
    fflush(stdout)
}

// MARK: - State shown in the strip

@Observable
final class SpikeState {
    var swiftUIHover = false      // from SwiftUI .onHover
    var appKitHover = false       // from an NSTrackingArea with .activeAlways
    var isDrafting = false
    var draft = ""
    var captured: [String] = []
    var isKey = false
}

// MARK: - The panel

final class StripPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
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
    }

    // Borderless panels can't become key by default; we need it for typing.
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

/// Container view that tracks hover at the AppKit level, even when the app is not active.
final class HoverTrackingView: NSView {
    var onHoverChange: ((Bool) -> Void)?
    private var area: NSTrackingArea?

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let area { removeTrackingArea(area) }
        let newArea = NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(newArea)
        area = newArea
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func mouseEntered(with event: NSEvent) { onHoverChange?(true) }
    override func mouseExited(with event: NSEvent) { onHoverChange?(false) }
}

// MARK: - SwiftUI content

struct StripView: View {
    @Bindable var state: SpikeState
    var onSubmit: (String) -> Void
    var onStartDraft: () -> Void
    @FocusState private var draftFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: "square")
                Text(state.captured.first ?? "Nothing to do · ⌥Space to add")
                    .lineLimit(1)
                    .truncationMode(.tail)
                Spacer(minLength: 4)
                Button { onStartDraft() } label: { Image(systemName: "plus") }
                    .buttonStyle(.borderless)
                    .opacity(state.swiftUIHover || state.appKitHover ? 1 : 0)
            }

            if state.isDrafting {
                TextField("New task…", text: $state.draft)
                    .textFieldStyle(.plain)
                    .focused($draftFocused)
                    .onSubmit {
                        let text = state.draft.trimmingCharacters(in: .whitespaces)
                        if !text.isEmpty { onSubmit(text) }
                        state.draft = ""
                        draftFocused = true
                    }
                    .onExitCommand { state.isDrafting = false; state.draft = "" }
                    .onAppear { draftFocused = true }
            }

            // Diagnostics for the spike checklist.
            Text("hover SwiftUI:\(state.swiftUIHover ? "Y" : "n")  AppKit:\(state.appKitHover ? "Y" : "n")  key:\(state.isKey ? "Y" : "n")  tasks:\(state.captured.count)")
                .font(.system(size: 9, design: .monospaced))
                .foregroundStyle(.secondary)
        }
        .font(.system(size: 13))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(width: 420, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 10))
        .onHover { inside in
            state.swiftUIHover = inside
            log("SwiftUI hover: \(inside)")
        }
        .onChange(of: state.isDrafting) { _, drafting in draftFocused = drafting }
    }
}

// MARK: - Global hotkey (Carbon, no Accessibility permission needed)

final class HotkeyService {
    private var hotKeyRef: EventHotKeyRef?
    private var handlerRef: EventHandlerRef?
    private let onPress: () -> Void

    init(keyCode: UInt32, modifiers: UInt32, onPress: @escaping () -> Void) {
        self.onPress = onPress

        var eventType = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let selfPtr = Unmanaged.passUnretained(self).toOpaque()
        let installStatus = InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData in
                guard let userData else { return noErr }
                let service = Unmanaged<HotkeyService>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async { service.onPress() }
                return noErr
            },
            1, &eventType, selfPtr, &handlerRef
        )

        let hotKeyID = EventHotKeyID(signature: OSType(0x5354534B) /* 'STSK' */, id: 1)
        let registerStatus = RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &hotKeyRef)
        log("Hotkey handler install status=\(installStatus), register status=\(registerStatus) (0 = OK)")
    }
}

// MARK: - App delegate

final class AppDelegate: NSObject, NSApplicationDelegate {
    let state = SpikeState()
    var panel: StripPanel!
    var hotkey: HotkeyService!
    var host: NSView!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory) // no Dock icon

        panel = StripPanel(contentRect: NSRect(x: 0, y: 0, width: 420, height: 60))

        let container = HoverTrackingView()
        container.onHoverChange = { [weak self] inside in
            self?.state.appKitHover = inside
            log("AppKit hover: \(inside)")
        }
        let host = NSHostingView(rootView: StripView(
            state: state,
            onSubmit: { [weak self] text in
                self?.state.captured.append(text)
                log("Captured: \(text)")
            },
            onStartDraft: { [weak self] in self?.startDraft(source: "+ button") }
        ))
        self.host = host
        host.sizingOptions = [.intrinsicContentSize]
        panel.contentView = host
        // AppKit hover tracker laid over the SwiftUI content; it never takes clicks (hitTest → nil).
        container.frame = host.bounds
        container.autoresizingMask = [.width, .height]
        host.addSubview(container)

        NotificationCenter.default.addObserver(forName: NSWindow.didBecomeKeyNotification, object: panel, queue: .main) { [weak self] _ in
            self?.state.isKey = true
            log("Panel became key. App active: \(NSApp.isActive)")
        }
        NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: panel, queue: .main) { [weak self] _ in
            guard let self else { return }
            self.state.isKey = false
            // Click-away rule: a draft with text is saved, an empty draft disappears.
            let text = self.state.draft.trimmingCharacters(in: .whitespaces)
            if !text.isEmpty { self.state.captured.append(text); log("Captured on click-away: \(text)") }
            self.state.draft = ""
            self.state.isDrafting = false
            DispatchQueue.main.async { self.positionPanel() } // shrink back
            log("Panel resigned key. Frontmost app: \(NSWorkspace.shared.frontmostApplication?.localizedName ?? "?")")
        }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            self?.positionPanel()
        }
        // Keep the panel's top edge pinned when its content grows (the draft row).
        NotificationCenter.default.addObserver(forName: NSView.frameDidChangeNotification, object: host, queue: .main) { [weak self] _ in
            self?.positionPanel()
        }
        host.postsFrameChangedNotifications = true

        positionPanel()
        panel.orderFrontRegardless()

        hotkey = HotkeyService(keyCode: UInt32(kVK_Space), modifiers: UInt32(optionKey)) { [weak self] in
            self?.startDraft(source: "Option+Space")
        }
    }

    /// Top center of the screen that has the menu bar, just under the menu bar / notch.
    func positionPanel() {
        guard let screen = NSScreen.screens.first, let host else { return }
        host.layoutSubtreeIfNeeded()
        let size = host.intrinsicContentSize
        let visible = screen.visibleFrame
        let gap: CGFloat = 6
        let origin = NSPoint(x: visible.midX - size.width / 2, y: visible.maxY - size.height - gap)
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        log("Panel frame: \(panel.frame), screen: \(screen.localizedName) visibleFrame: \(visible)")
    }

    func startDraft(source: String) {
        let frontmost = NSWorkspace.shared.frontmostApplication?.localizedName ?? "?"
        log("Start draft via \(source). Frontmost app before: \(frontmost)")
        state.isDrafting = true
        DispatchQueue.main.async { self.positionPanel() } // grow for the draft row
        panel.orderFrontRegardless()
        panel.makeKey()
        log("After makeKey: panel.isKey=\(panel.isKeyWindow), app active=\(NSApp.isActive), frontmost=\(NSWorkspace.shared.frontmostApplication?.localizedName ?? "?")")
    }
}

// MARK: - Entry point

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
