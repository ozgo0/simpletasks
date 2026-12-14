import Foundation
import Observation

/// The single source of truth the UI talks to (system-architecture.md → CardStore).
///
/// Wraps a `Board` with:
/// - **Undo/redo** for delete, complete, reopen, move and reorder. Each is undone by restoring the
///   board as it was before; boards are small values, so snapshots are cheap and always correct.
///   Title/note typing is left to the text field's own undo.
/// - **Saving**: structural changes are written immediately; title/note typing is debounced.
@MainActor
@Observable
public final class CardStore {
    public private(set) var board: Board
    /// What happened when the file was loaded at launch (e.g. a corrupt file was moved aside).
    public let loadResult: Persistence.LoadResult
    /// The last save failure, if any. Cleared by the next successful save.
    public private(set) var lastSaveError: String?

    @ObservationIgnored public let undoManager: UndoManager
    @ObservationIgnored private let persistence: Persistence
    @ObservationIgnored private let saveDelay: Duration
    @ObservationIgnored private let now: () -> Date
    @ObservationIgnored private let calendar: Calendar
    @ObservationIgnored private var pendingSave: Task<Void, Never>?

    public init(
        persistence: Persistence = .defaultLocation(),
        undoManager: UndoManager = UndoManager(),
        saveDelay: Duration = .milliseconds(500),
        now: @escaping () -> Date = Date.init,
        calendar: Calendar = .current
    ) {
        self.calendar = calendar
        self.persistence = persistence
        self.undoManager = undoManager
        self.saveDelay = saveDelay
        self.now = now
        let result = persistence.load()
        self.loadResult = result
        self.board = result.board
    }

    // MARK: Actions with undo

    @discardableResult
    public func add(title: String, note: String = "", at index: Int? = nil) -> Card? {
        var added: Card?
        apply("Add Task") { $0.add(title: title, note: note, at: index, now: now()).map { added = $0 } != nil }
        return added
    }

    @discardableResult
    public func complete(_ id: UUID) -> Bool {
        apply("Complete Task") { [now] in $0.complete(id, now: now()) }
    }

    @discardableResult
    public func reopen(_ id: UUID) -> Bool {
        apply("Reopen Task") { $0.reopen(id) }
    }

    @discardableResult
    public func move(_ id: UUID, to stage: Stage) -> Bool {
        apply("Move Task") { [now] in $0.move(id, to: stage, now: now()) }
    }

    /// Today, in the store's calendar.
    public var today: Day { Day(now(), calendar: calendar) }

    /// Hold until `day` (decision #65). Undoable.
    @discardableResult
    public func hold(_ id: UUID, until day: Day) -> Bool {
        let today = today
        return apply("Hold Task") { $0.hold(id, until: day, today: today) }
    }

    /// Remove a held card's return date. Undoable.
    @discardableResult
    public func clearReturnDate(_ id: UUID) -> Bool {
        apply("Clear Return Date") { $0.clearReturnDate(id) }
    }

    // MARK: Repeats (decisions #67–#69)

    public func isLate(_ id: UUID) -> Bool { board.isLate(id, today: today) }

    /// Add a repeat rule; if its first day is today, its first card appears at once. Undoable.
    @discardableResult
    public func addRule(title: String, note: String = "", schedule: RepeatRule.Schedule) -> RepeatRule? {
        var added: RepeatRule?
        let today = today, now = now()
        apply("Add Repeat") { board in
            added = board.addRule(title: title, note: note, schedule: schedule, today: today, now: now)
            guard added != nil else { return false }
            board.makeRepeatCards(today: today, now: now)
            return true
        }
        return added
    }

    /// Right-click → Repeat…: the card becomes the first card of a new rule. Undoable.
    @discardableResult
    public func makeRepeat(fromCard id: UUID, schedule: RepeatRule.Schedule) -> RepeatRule? {
        var made: RepeatRule?
        let today = today, now = now()
        apply("Repeat Task") { board in
            made = board.makeRepeat(fromCard: id, schedule: schedule, today: today, now: now)
            return made != nil
        }
        return made
    }

    @discardableResult
    public func updateRule(_ id: UUID, title: String, note: String, schedule: RepeatRule.Schedule) -> Bool {
        let today = today
        return apply("Edit Repeat") { $0.updateRule(id, title: title, note: note, schedule: schedule, today: today) }
    }

    @discardableResult
    public func deleteRule(_ id: UUID) -> Bool {
        apply("Delete Repeat") { $0.deleteRule(id) }
    }

    /// Make the cards whose scheduled day has come. Call with `returnDueCards`. Not undoable, like returns.
    @discardableResult
    public func makeRepeatCards() -> [UUID] {
        let made = board.makeRepeatCards(today: today, now: now())
        guard !made.isEmpty else { return [] }
        undoManager.removeAllActions()
        pendingSave?.cancel()
        pendingSave = nil
        save()
        return made
    }

    /// Move held cards whose return date has come to the top of To Do. Call at launch, when the
    /// Mac wakes and when the day changes. Not undoable: undo history is cleared when a card returns,
    /// so undoing an older action can't put a returned card back on hold.
    @discardableResult
    public func returnDueCards() -> [UUID] {
        let moved = board.returnDueCards(today: today)
        guard !moved.isEmpty else { return [] }
        undoManager.removeAllActions()
        pendingSave?.cancel()
        pendingSave = nil
        save()
        return moved
    }

    @discardableResult
    public func reorder(_ id: UUID, to index: Int) -> Bool {
        apply("Reorder Task") { $0.reorder(id, to: index) }
    }

    @discardableResult
    public func delete(_ id: UUID) -> Bool {
        apply("Delete Task") { $0.delete(id) != nil }
    }

    // MARK: Text edits (no store-level undo, debounced save)

    @discardableResult
    public func updateTitle(_ id: UUID, to title: String) -> Bool {
        guard board.updateTitle(id, to: title) else { return false }
        scheduleSave()
        return true
    }

    @discardableResult
    public func updateNote(_ id: UUID, to note: String) -> Bool {
        guard board.updateNote(id, to: note) else { return false }
        scheduleSave()
        return true
    }

    // MARK: Saving

    /// Write any pending change now. Call on quit.
    public func flush() {
        guard pendingSave != nil else { return }
        pendingSave?.cancel()
        pendingSave = nil
        save()
    }

    // MARK: Private

    /// Run a board change; if it changed anything, register undo and save.
    @discardableResult
    private func apply(_ actionName: String, _ change: (inout Board) -> Bool) -> Bool {
        let before = board
        guard change(&board) else { return false }
        registerUndo(restoring: before, actionName: actionName)
        pendingSave?.cancel()
        pendingSave = nil
        save()
        return true
    }

    private func registerUndo(restoring snapshot: Board, actionName: String) {
        let manual = !undoManager.groupsByEvent
        if manual { undoManager.beginUndoGrouping() }
        undoManager.registerUndo(withTarget: self) { store in
            MainActor.assumeIsolated {
                // Registering again inside undo produces the matching redo.
                store.registerUndo(restoring: store.board, actionName: actionName)
                store.board = snapshot
                store.save()
            }
        }
        undoManager.setActionName(actionName)
        if manual { undoManager.endUndoGrouping() }
    }

    private func scheduleSave() {
        pendingSave?.cancel()
        let delay = saveDelay
        pendingSave = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            self?.pendingSave = nil
            self?.save()
        }
    }

    private func save() {
        do {
            try persistence.save(board)
            lastSaveError = nil
        } catch {
            lastSaveError = error.localizedDescription
        }
    }
}
