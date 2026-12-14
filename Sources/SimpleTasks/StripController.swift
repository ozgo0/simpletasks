import AppKit
import SimpleTasksCore
import SwiftUI


/// How tall the strip is (glossary.md → Collapsed / Expanded).
enum StripMode: String {
    /// One line: the current task.
    case collapsed
    /// Expand button: 5 rows, scrollable, with To Do | On Hold | Done tabs.
    case expanded
    /// Tucked away into a small ⌄ pill, so it doesn't cover what's under it. Click the pill to bring
    /// the one-line strip back (decision #78).
    case tucked
}

/// The floating copy of a card while it's dragged (decision #60).
struct DragGhost: Equatable {
    var card: Card
    var stage: Stage
    /// Top-left in the strip's coordinate space.
    var origin: CGPoint
    var size: CGSize
    /// Where the mouse grabbed the card, so it shrinks toward the pointer.
    var anchor: UnitPoint = .center
    /// Picked up: tilted, a bit larger, deeper shadow.
    var lifted = false
    /// Over another tab: shrinks a little to show it will go in.
    var overTab = false
    /// Dropped on a tab: shrinks into it and fades.
    var vanishing = false
}

/// UI state of the strip that isn't task data.
@MainActor
@Observable
final class StripModel {
    var mode: StripMode = .collapsed
    /// Selected tab in Expanded. To Do every time Expanded opens.
    var tab: Stage = .todo

    /// Hover controls visible.
    var showControls = false

    var isDrafting = false
    var draftText = ""
    /// Where the draft's cards go in To Do: nil is the end; a number is that position, so cards
    /// started with the shortcut go to the top and keep their typed order (decision #77).
    var draftIndex: Int?
    /// Title of the card just added from this draft, shown as confirmation in the placeholder.
    var lastAdded: String?
    /// Bumped to ask the view to (re)focus the draft field.
    var focusRequest = 0
    /// Bumped when the field didn't get the cursor: the view drops and retakes focus, since
    /// setting a focus it believes it already has does nothing.
    var refocusRequest = 0
    /// Checkbox ticked; the card moves to Done a moment later so you see the tick.
    var completingID: UUID?
    /// The card whose note panel is open (one at a time).
    var openNoteID: UUID?
    /// The card whose title is being renamed in place (double-click or Right-click → Rename).
    var renamingID: UUID?
    /// Title before renaming, restored if Esc cancels.
    var renameOriginal: String?
    /// While dragging a card: the tab under the mouse, if dropping there would move it.
    var dropStage: Stage?
    /// Tab positions in the strip, so a dragged card can tell which tab it's over.
    var tabFrames: [Stage: CGRect] = [:]
    /// The card being dragged, drawn above the whole strip so the list doesn't clip it.
    var ghost: DragGhost?
    /// A tab that just received a dropped card: pops briefly.
    var pulseStage: Stage?
    var shortcutLabel = Shortcut.optionSpace.label
    /// The ↻ Repeats tab is showing instead of a stage (decision #67).
    var showingRepeats = false
    /// The open repeat form, if any.
    var ruleDraft: RuleDraft?
    /// The card whose "Pick a date…" calendar is open.
    var datePickerID: UUID?
    /// Today, for Hold until choices and return-date tooltips. Updated when the day changes.
    var today = Day(Date())

    /// Rows visible in Expanded; scroll for more.
    static let expandedRows = 5
}

/// Owns the panel: its mode, size, position, drafts and focus (system-architecture.md → StripController).
@MainActor
final class StripController {
    let store: CardStore
    let model = StripModel()
    let panel = StripPanel()

    private var hideControlsTask: Task<Void, Never>?
    /// Brings the strip back after "Hide for an Hour". Not remembered across launches.
    private var snoozeTask: Task<Void, Never>?
    /// The app you were in when the strip took the keyboard, so Esc can hand it back.
    private var previousApp: NSRunningApplication?
    private let defaults = UserDefaults.standard
    /// The old remembered mode (before decision #74). Removed at launch.
    private let modeKey = "stripMode"
    /// Watches for clicks in other apps, to collapse the strip (decision #74).
    private var outsideClickMonitor: Any?

    init(store: CardStore) {
        self.store = store
        defaults.removeObject(forKey: modeKey) // always start collapsed (decision #74)
        updateClickFocus()

        let view = StripView(store: store, model: model, actions: StripActions(
            startDraft: { [unowned self] in startDraft() },
            submitDraft: { [unowned self] in apply(DraftRules.onEnter(model.draftText), returnFocus: true) },
            escapeDraft: { [unowned self] in escape() },
            complete: { [unowned self] id in complete(id) },
            reopen: { [unowned self] id in reopen(id) },
            expand: { [unowned self] in expand() },
            collapse: { [unowned self] in collapse() },
            tuck: { [unowned self] in tuck() },
            selectTab: { [unowned self] stage in closeNote(); saveRule(); model.showingRepeats = false; model.tab = stage },
            toggleNote: { [unowned self] id in toggleNote(id) },
            closeNote: { [unowned self] in closeNote() },
            clickEmpty: { [unowned self] in clickEmpty() },
            startRename: { [unowned self] id in startRename(id) },
            endRename: { [unowned self] cancel in endRename(cancel: cancel) },
            dropOnStage: { [unowned self] id, stage in dropOnStage(id, stage) },
            shadowChanged: { [unowned self] in dragShadowChanged() },
            updateTitle: { id, title in _ = store.updateTitle(id, to: title) },
            updateNote: { id, note in _ = store.updateNote(id, to: note) },
            reorder: { id, index in _ = store.reorder(id, to: index) },
            move: { [unowned self] id, stage in move(id, to: stage) },
            hold: { [unowned self] id, day in hold(id, until: day) },
            clearReturnDate: { [unowned self] id in clearReturnDate(id) },
            pickReturnDate: { [unowned self] id in pickReturnDate(id) },
            delete: { [unowned self] id in delete(id) },
            isLate: { [unowned self] id in store.board.isLate(id, today: model.today) },
            selectRepeats: { [unowned self] in selectRepeats() },
            addRepeat: { [unowned self] in openRuleForm(RuleDraft(kind: .new, today: store.today)) },
            toggleRule: { [unowned self] id in toggleRule(id) },
            saveRule: { [unowned self] in saveRule(); returnKeyboardIfCollapsed() },
            cancelRule: { [unowned self] in cancelRule() },
            deleteRule: { [unowned self] id in deleteRule(id) },
            repeatCard: { [unowned self] id in repeatCard(id) },
            hoverChanged: { [unowned self] inside in hoverChanged(inside) },
            sizeChanged: { [unowned self] size in place(size: size) },
            hideForAnHour: { [unowned self] in hideForAnHour() },
            quit: { NSApp.terminate(nil) }
        ))
        let host = FirstMouseHostingView(rootView: view)
        host.sizingOptions = []
        panel.contentView = host
        panel.onUndo = { [unowned self] in undo() }
        panel.onRedo = { [unowned self] in redo() }
        panel.onEscape = { [unowned self] in escape() }

        NotificationCenter.default.addObserver(forName: NSWindow.didResignKeyNotification, object: panel, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.panelLostKeyboard() }
        }
        // A click in another app (or on the desktop) collapses the expanded strip. A global monitor sees
        // only other apps' clicks, so the strip's own popovers and menus never trigger it, and it needs no
        // permission: it learns only that a click happened. ⌘Tab and changing desktops don't collapse.
        outsideClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown, .otherMouseDown]) { [weak self] _ in
            MainActor.assumeIsolated { self?.clickedOutside() }
        }

        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.place(size: self.panel.frame.size)
            }
        }
    }

    func show() {
        snoozeTask?.cancel()
        snoozeTask = nil
        panel.orderFrontRegardless()
    }

    // MARK: Hide for an Hour

    /// Hidden by "Hide for an Hour".
    var isHidden: Bool { snoozeTask != nil }

    /// Hide the strip for 60 minutes. ⌥Space or the menu bar's Show Now brings it back early.
    func hideForAnHour() {
        closeNote()
        if model.isDrafting { apply(DraftRules.onClickAway(model.draftText)) }
        returnKeyboard()
        panel.orderOut(nil)
        snoozeTask?.cancel()
        snoozeTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(60 * 60))
            guard !Task.isCancelled else { return }
            self?.show()
        }
    }

    // MARK: Position

    /// Top center of the screen with the menu bar, just under the menu bar / notch. Grows downward only.
    private func place(size: CGSize) {
        guard let screen = NSScreen.screens.first, size.width > 0, size.height > 0 else { return }
        let visible = screen.visibleFrame
        let gap: CGFloat = 6
        let frame = NSRect(
            x: (visible.midX - size.width / 2).rounded(),
            y: visible.maxY - gap - size.height,
            width: size.width,
            height: size.height
        )
        guard frame != panel.frame else { return }
        panel.setFrame(frame, display: true)
        panel.invalidateShadow()
    }


    // MARK: Modes

    private func expand() {
        model.tab = .todo
        model.showingRepeats = false
        setMode(.expanded)
    }

    private func collapse() {
        setMode(.collapsed)
    }

    /// The middle ⌃ on the one-line strip: shrink into the ⌄ pill (decision #78).
    private func tuck() {
        if model.isDrafting { apply(DraftRules.onClickAway(model.draftText)) }
        model.datePickerID = nil
        setMode(.tucked)
        returnKeyboard()
    }

    private func setMode(_ mode: StripMode) {
        endRename(cancel: false)
        closeNote()
        saveRule()
        withAnimation(.easeOut(duration: 0.15)) { model.mode = mode }
        updateClickFocus()
        updateWindowShadow()
        // Take the keyboard as the strip expands, not on the first click inside it: becoming key
        // mid-press cancels SwiftUI's drag, so the first try to drag a card did nothing.
        if mode == .expanded { takeKeyboard() }
    }

    /// You clicked in another app. Collapse, by the click-away rules: typed text is saved, an empty
    /// new-card field disappears, an open calendar closes. The app you clicked keeps the keyboard.
    private func clickedOutside() {
        guard model.mode == .expanded, model.ghost == nil else { return }
        model.datePickerID = nil
        if model.isDrafting { apply(DraftRules.onClickAway(model.draftText)) }
        setMode(.collapsed)
    }

    /// Expanded: any click on the strip gives it the keyboard, so Esc and ⌘Z always reach it.
    /// Collapsed: the checkbox and + never take the keyboard from your app (decision #35).
    private func updateClickFocus() {
        panel.becomesKeyOnlyIfNeeded = model.mode != .expanded
    }

    /// Esc: close any new-card field, collapse, and give the keyboard back (decision #41).
    private func escape() {
        // Esc while renaming only cancels the rename.
        if model.renamingID != nil { endRename(cancel: true); return }
        // Esc in the repeat form only closes the form.
        if model.ruleDraft != nil { cancelRule(); return }
        closeNote()
        if model.isDrafting { apply(DraftRules.onEscape(model.draftText)) }
        if model.mode == .expanded { setMode(.collapsed) } // Esc leaves the pill tucked
        returnKeyboard()
    }

    // MARK: Hover

    private func hoverChanged(_ inside: Bool) {
        hideControlsTask?.cancel()
        if inside {
            model.showControls = true
        } else {
            // Short delay so you can move from the strip down to the buttons.
            hideControlsTask = Task { [weak self] in
                try? await Task.sleep(for: .milliseconds(500))
                guard !Task.isCancelled else { return }
                self?.model.showControls = false
            }
        }
    }

    // MARK: Drafts

    /// The shortcut adds at the top of To Do; + and "+ Add a card" add at the end (decision #77).
    func startDraft(atTop: Bool = false) {
        // Tucked: bring the strip back first. The new-card field lives in the strip, and it can't take
        // the cursor while the window is still the size of the pill, so start it once the window has grown.
        if model.mode == .tucked {
            setMode(.collapsed)
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(60))
                self?.startDraft(atTop: atTop)
            }
            return
        }
        endRename(cancel: false)
        model.draftIndex = atTop ? 0 : nil
        closeNote()
        model.tab = .todo // new cards go to To Do
        model.isDrafting = true
        model.lastAdded = nil
        model.focusRequest += 1
        takeKeyboard()
        focusDraftSoon()
    }

    /// Make sure the cursor ends up in the new-card field. The field asks for focus when it appears,
    /// but after a click (+, "+ Add a card") macOS hands the keyboard to the window itself when the
    /// click ends, and that request is lost: you had to click the field before typing. So check a few
    /// times in the first 0.3 s and ask again only if the field still doesn't have the cursor.
    private func focusDraftSoon() {
        Task { @MainActor [weak self] in
            for delay in [30, 100, 170, 300] {
                try? await Task.sleep(for: .milliseconds(delay))
                guard let self, self.model.isDrafting, self.panel.isKeyWindow else { return }
                if self.panel.firstResponder is NSTextView { return } // typing goes to the field
                self.model.refocusRequest += 1
            }
        }
    }

    private func apply(_ outcome: DraftOutcome, returnFocus: Bool = false) {
        switch outcome {
        case .saveAndContinue(let title):
            withAnimation(.easeOut(duration: 0.15)) {
                if store.add(title: title, at: model.draftIndex) != nil, let index = model.draftIndex {
                    model.draftIndex = index + 1 // the next one goes under it
                }
            }
            model.lastAdded = title
            model.draftText = ""
            model.focusRequest += 1
        case .saveAndClose(let title):
            store.add(title: title, at: model.draftIndex)
            endDraft(returnFocus: returnFocus)
        case .close:
            endDraft(returnFocus: returnFocus)
        }
    }

    private func endDraft(returnFocus: Bool) {
        model.isDrafting = false
        model.draftText = ""
        model.draftIndex = nil
        model.lastAdded = nil
        if returnFocus { returnKeyboard() }
    }

    // MARK: Notes (Step 5)

    /// Click a card: open its note panel under it; click it again to close.
    private func toggleNote(_ id: UUID) {
        endRename(cancel: false)
        if model.openNoteID == id { closeNote(); return }
        if model.isDrafting { apply(DraftRules.onClickAway(model.draftText)) }
        withAnimation(.easeOut(duration: 0.15)) { model.openNoteID = id }
        takeKeyboard()
    }

    /// Empty strip space clicked: close the note, and the new-card field by the click-away rule
    /// (empty disappears, typed text is saved).
    private func clickEmpty() {
        endRename(cancel: false)
        closeNote()
        saveRule()
        if model.isDrafting { apply(DraftRules.onClickAway(model.draftText)) }
    }

    private func closeNote() {
        guard model.openNoteID != nil else { return }
        withAnimation(.easeOut(duration: 0.15)) { model.openNoteID = nil }
        store.flush() // write typing now rather than after the debounce
    }

    // MARK: Rename (decision #57)

    /// Double-click a card's title, or Right-click → Rename: edit it in place.
    private func startRename(_ id: UUID) {
        if model.renamingID == id { return }
        endRename(cancel: false)
        if model.isDrafting { apply(DraftRules.onClickAway(model.draftText)) }
        model.renameOriginal = store.board.card(id)?.title
        model.renamingID = id
        takeKeyboard()
    }

    /// Enter / click away keeps the new title (typing is saved as you go; an empty title never is).
    /// Esc puts the old title back.
    private func endRename(cancel: Bool) {
        guard let id = model.renamingID else { return }
        if cancel, let original = model.renameOriginal {
            _ = store.updateTitle(id, to: original)
        }
        model.renamingID = nil
        model.renameOriginal = nil
        store.flush()
    }

    // MARK: Drag to a tab (decision #58)

    /// Called inside the drop animation, so the list closes the gap smoothly.
    /// Done completes the card straight away: the drop itself is the confirmation.
    private func dropOnStage(_ id: UUID, _ stage: Stage) {
        if model.openNoteID == id { closeNote() }
        if stage == .done {
            _ = store.complete(id)
        } else {
            _ = store.move(id, to: stage)
        }
        takeKeyboard() // so ⌘Z can undo it right away
        model.pulseStage = stage
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(220))
            if self?.model.pulseStage == stage { self?.model.pulseStage = nil }
        }
    }

    /// macOS builds the window shadow from everything visible in the window. While a card is dragged,
    /// its soft shadow joins that shape and macOS outlines it with a hard line, so the system shadow
    /// is switched off during a drag and the strip draws its own (decision #63).
    private func dragShadowChanged() {
        updateWindowShadow()
    }

    /// The system shadow is off while a card is dragged (decision #63) and while tucked: around the
    /// tiny pill it reads as a hard dark rim, not a soft shadow (decision #78).
    private func updateWindowShadow() {
        panel.hasShadow = model.ghost == nil && model.mode != .tucked
        panel.invalidateShadow()
    }

    // MARK: Keyboard

    /// Make the strip receive keys (draft typing, ⌘Z) without making it the active app.
    private func takeKeyboard() {
        if let front = NSWorkspace.shared.frontmostApplication, front != .current {
            previousApp = front
        }
        show()
        panel.makeKey()
    }

    /// Hand the keyboard back to the app you're in. The strip never becomes the active app, so that's
    /// the frontmost app now; `previousApp` (recorded when the strip last took the keyboard) can be an
    /// app you've left since, and activating it would switch you away.
    private func returnKeyboard() {
        guard panel.isKeyWindow else { return }
        panel.orderOut(nil)
        panel.orderFrontRegardless()
        if let front = NSWorkspace.shared.frontmostApplication, front != .current {
            front.activate()
        } else {
            previousApp?.activate()
        }
    }

    /// You clicked somewhere else.
    private func panelLostKeyboard() {
        endRename(cancel: false)
        closeNote()
        saveRule()
        guard model.isDrafting else { return }
        apply(DraftRules.onClickAway(model.draftText))
    }

    // MARK: Complete / reopen

    private func complete(_ id: UUID) {
        model.completingID = id
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(250))
            guard let self else { return }
            withAnimation(.easeOut(duration: 0.15)) { _ = self.store.complete(id) }
            self.model.completingID = nil
        }
    }

    private func reopen(_ id: UUID) {
        withAnimation(.easeOut(duration: 0.15)) { _ = store.reopen(id) }
    }

    // MARK: Organize (Step 4)

    /// Right-click → Move to On Hold / To Do. Takes the keyboard so ⌘Z can undo it right away.
    private func move(_ id: UUID, to stage: Stage) {
        if model.openNoteID == id { closeNote() }
        withAnimation(.easeOut(duration: 0.15)) { _ = store.move(id, to: stage) }
        takeKeyboard()
    }

    // MARK: Hold until (decisions #65, #66)

    /// Right-click → Hold until ▸. From To Do the card goes to the bottom of On Hold.
    private func hold(_ id: UUID, until day: Day) {
        if model.openNoteID == id, store.board.locate(id)?.stage == .todo { closeNote() }
        withAnimation(.easeOut(duration: 0.15)) { _ = store.hold(id, until: day) }
        takeKeyboard()
    }

    private func clearReturnDate(_ id: UUID) {
        withAnimation(.easeOut(duration: 0.15)) { _ = store.clearReturnDate(id) }
        takeKeyboard()
    }

    /// Open (or, with nil, close) the "Pick a date…" calendar under a card.
    private func pickReturnDate(_ id: UUID?) {
        model.today = store.today
        if id != nil { endRename(cancel: false); takeKeyboard() }
        model.datePickerID = id
    }

    // MARK: Repeats (decisions #67–#69)

    private func selectRepeats() {
        closeNote()
        endRename(cancel: false)
        if model.isDrafting { apply(DraftRules.onClickAway(model.draftText)) }
        model.showingRepeats = true
    }

    private func openRuleForm(_ draft: RuleDraft) {
        saveRule()
        closeNote()
        endRename(cancel: false)
        if model.isDrafting { apply(DraftRules.onClickAway(model.draftText)) }
        model.today = store.today
        if model.mode != .expanded { setMode(.expanded) }
        model.showingRepeats = true
        withAnimation(.easeOut(duration: 0.15)) { model.ruleDraft = draft }
        takeKeyboard()
    }

    private func toggleRule(_ id: UUID) {
        if model.ruleDraft?.kind == .edit(id) { saveRule(); return }
        guard let rule = store.board.rule(id) else { return }
        openRuleForm(RuleDraft(editing: rule))
    }

    /// Right-click → Repeat…: the form opens in the ↻ tab with the card's title and note.
    private func repeatCard(_ id: UUID) {
        guard let card = store.board.card(id) else { return }
        openRuleForm(RuleDraft(kind: .fromCard(id), title: card.title, note: card.note, today: store.today))
    }

    /// Enter or click-away: save the open form. An empty title isn't saved.
    private func saveRule() {
        guard let draft = model.ruleDraft else { return }
        let today = store.today
        let schedule = draft.schedule(today: today)
        withAnimation(.easeOut(duration: 0.15)) {
            model.ruleDraft = nil
            guard draft.hasTitle else { return }
            switch draft.kind {
            case .new:
                store.addRule(title: draft.title, note: draft.note, schedule: schedule)
            case .edit(let id):
                store.updateRule(id, title: draft.title, note: draft.note, schedule: schedule)
            case .fromCard(let id):
                guard let rule = store.makeRepeat(fromCard: id, schedule: schedule) else { return }
                // Title or note changed in the form: the card and the rule both take it.
                if let card = store.board.card(id), card.title != draft.title || card.note != draft.note {
                    store.updateRule(rule.id, title: draft.title, note: draft.note, schedule: rule.schedule)
                    store.updateTitle(id, to: draft.title)
                    store.updateNote(id, to: draft.note)
                }
            }
        }
        store.flush()
    }

    private func cancelRule() {
        withAnimation(.easeOut(duration: 0.15)) { model.ruleDraft = nil }
    }

    /// Right-click a rule → Delete. No confirmation; ⌘Z undoes it.
    private func deleteRule(_ id: UUID) {
        if model.ruleDraft?.kind == .edit(id) { model.ruleDraft = nil }
        withAnimation(.easeOut(duration: 0.15)) { _ = store.deleteRule(id) }
        takeKeyboard()
    }

    private func returnKeyboardIfCollapsed() {
        if model.mode != .expanded { returnKeyboard() }
    }

    /// Daily changes: held cards whose return date has come go to the top of To Do, and repeat rules
    /// make the cards whose day has come. Called at launch, when the Mac wakes, when the day changes,
    /// and every few minutes as a fallback.
    func returnDueCards() {
        model.today = store.today
        var moved: [UUID] = []
        withAnimation(.easeOut(duration: 0.15)) {
            moved = store.returnDueCards()
            _ = store.makeRepeatCards()
        }
        guard !moved.isEmpty else { return }
        if let open = model.openNoteID, moved.contains(open) { closeNote() }
        if let renaming = model.renamingID, moved.contains(renaming) { endRename(cancel: false) }
        if let picking = model.datePickerID, moved.contains(picking) { model.datePickerID = nil }
    }

    /// Right-click → Delete. No confirmation; takes the keyboard so ⌘Z can undo it right away.
    private func delete(_ id: UUID) {
        if model.openNoteID == id { closeNote() }
        withAnimation(.easeOut(duration: 0.15)) { _ = store.delete(id) }
        takeKeyboard()
    }

    private func undo() {
        guard store.undoManager.canUndo else { NSSound.beep(); return }
        withAnimation(.easeOut(duration: 0.15)) { store.undoManager.undo() }
    }

    private func redo() {
        guard store.undoManager.canRedo else { NSSound.beep(); return }
        withAnimation(.easeOut(duration: 0.15)) { store.undoManager.redo() }
    }
}
