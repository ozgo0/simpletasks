import Foundation
import Testing
@testable import SimpleTasksCore

/// Every transition in data-model.md → Transitions, plus the invariants.
struct BoardTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    let t1 = Date(timeIntervalSince1970: 1_800_000_100)

    /// A board with To Do [A, B, C].
    func boardABC() -> (Board, Card, Card, Card) {
        var board = Board()
        let a = board.add(title: "A", now: t0)!
        let b = board.add(title: "B", now: t0)!
        let c = board.add(title: "C", now: t0)!
        return (board, a, b, c)
    }

    func titles(_ board: Board, _ stage: Stage) -> [String] {
        board.cards(in: stage).map(\.title)
    }

    // MARK: Add

    @Test func addGoesToBottomOfToDo() {
        let (board, a, _, _) = boardABC()
        #expect(titles(board, .todo) == ["A", "B", "C"])
        #expect(board.currentTask?.id == a.id)
        #expect(board.invariantViolations.isEmpty)
    }

    @Test func addAtIndexInsertsThere() {
        var (board, _, _, _) = boardABC()
        let x = board.add(title: "X", at: 0, now: t0)!
        board.add(title: "Y", at: 1, now: t0)
        board.add(title: "Z", at: 99, now: t0) // clamped to the end
        #expect(titles(board, .todo) == ["X", "Y", "A", "B", "C", "Z"])
        #expect(board.currentTask?.id == x.id)
        #expect(board.invariantViolations.isEmpty)
    }

    @Test func addTrimsAndFlattensTitle() throws {
        var board = Board()
        let added = board.add(title: "  Buy\nmilk  ", now: t0)
        let card = try #require(added)
        #expect(card.title == "Buy milk")
        #expect(card.createdAt == t0)
        #expect(card.completedAt == nil)
    }

    @Test(arguments: ["", "   ", "\n", " \n\t "])
    func addRejectsEmptyTitle(_ title: String) {
        var board = Board()
        do { let ok = board.add(title: title, now: t0) == nil; #expect(ok) }
        #expect(board.todo.isEmpty)
    }

    @Test func currentTaskIsNilWhenToDoEmpty() {
        #expect(Board().currentTask == nil)
    }

    // MARK: Complete / reopen

    @Test func completeMovesToTopOfDoneWithTimestamp() {
        var (board, a, b, _) = boardABC()
        do { let ok = board.complete(a.id, now: t0); #expect(ok) }
        do { let ok = board.complete(b.id, now: t1); #expect(ok) }
        #expect(titles(board, .todo) == ["C"])
        #expect(titles(board, .done) == ["B", "A"]) // newest first
        #expect(board.card(b.id)?.completedAt == t1)
        #expect(board.currentTask?.title == "C")
        #expect(board.invariantViolations.isEmpty)
    }

    @Test func completeFromOnHold() {
        var (board, a, _, _) = boardABC()
        board.move(a.id, to: .onHold, now: t0)
        do { let ok = board.complete(a.id, now: t1); #expect(ok) }
        #expect(board.onHold.isEmpty)
        #expect(titles(board, .done) == ["A"])
    }

    @Test func completeIsNoOpInDone() {
        var (board, a, _, _) = boardABC()
        board.complete(a.id, now: t0)
        do { let ok = !board.complete(a.id, now: t1); #expect(ok) }
        #expect(board.card(a.id)?.completedAt == t0)
    }

    @Test func reopenGoesToBottomOfToDoAndClearsTimestamp() {
        var (board, a, _, _) = boardABC()
        board.complete(a.id, now: t0)
        do { let ok = board.reopen(a.id); #expect(ok) }
        #expect(titles(board, .todo) == ["B", "C", "A"])
        #expect(board.card(a.id)?.completedAt == nil)
        #expect(board.invariantViolations.isEmpty)
    }

    @Test func reopenOnlyWorksFromDone() {
        var (board, a, _, _) = boardABC()
        do { let ok = !board.reopen(a.id); #expect(ok) }
        #expect(titles(board, .todo) == ["A", "B", "C"])
    }

    // MARK: Move

    @Test func moveToOnHoldGoesToBottom() {
        var (board, a, b, _) = boardABC()
        board.move(a.id, to: .onHold, now: t0)
        board.move(b.id, to: .onHold, now: t0)
        #expect(titles(board, .onHold) == ["A", "B"])
        #expect(titles(board, .todo) == ["C"])
    }

    @Test func moveBackToToDoGoesToBottom() {
        var (board, a, _, _) = boardABC()
        board.move(a.id, to: .onHold, now: t0)
        do { let ok = board.move(a.id, to: .todo, now: t0); #expect(ok) }
        #expect(titles(board, .todo) == ["B", "C", "A"])
    }

    @Test func moveFromDoneToToDoClearsTimestamp() {
        var (board, a, _, _) = boardABC()
        board.complete(a.id, now: t0)
        board.move(a.id, to: .todo, now: t1)
        #expect(board.card(a.id)?.completedAt == nil)
        #expect(board.invariantViolations.isEmpty)
    }

    @Test func moveToSameStageIsNoOp() {
        var (board, a, _, _) = boardABC()
        do { let ok = !board.move(a.id, to: .todo, now: t0); #expect(ok) }
        #expect(titles(board, .todo) == ["A", "B", "C"])
    }

    @Test func actionsOnUnknownIdAreNoOps() {
        var (board, _, _, _) = boardABC()
        let before = board
        let ghost = UUID()
        do { let ok = !board.complete(ghost, now: t0); #expect(ok) }
        do { let ok = !board.reopen(ghost); #expect(ok) }
        do { let ok = !board.move(ghost, to: .onHold, now: t0); #expect(ok) }
        do { let ok = !board.reorder(ghost, to: 0); #expect(ok) }
        do { let ok = board.delete(ghost) == nil; #expect(ok) }
        do { let ok = !board.updateTitle(ghost, to: "x"); #expect(ok) }
        do { let ok = !board.updateNote(ghost, to: "x"); #expect(ok) }
        #expect(board == before)
    }

    // MARK: Reorder

    @Test func reorderToTopChangesCurrentTask() {
        var (board, _, _, c) = boardABC()
        do { let ok = board.reorder(c.id, to: 0); #expect(ok) }
        #expect(titles(board, .todo) == ["C", "A", "B"])
        #expect(board.currentTask?.id == c.id)
    }

    @Test func reorderDown() {
        var (board, a, _, _) = boardABC()
        board.reorder(a.id, to: 2)
        #expect(titles(board, .todo) == ["B", "C", "A"])
    }

    @Test func reorderClampsOutOfRange() {
        var (board, a, _, c) = boardABC()
        board.reorder(a.id, to: 99)
        #expect(titles(board, .todo) == ["B", "C", "A"])
        board.reorder(c.id, to: -5)
        #expect(titles(board, .todo) == ["C", "B", "A"])
    }

    @Test func reorderToSameIndexIsNoOp() {
        var (board, _, b, _) = boardABC()
        do { let ok = !board.reorder(b.id, to: 1); #expect(ok) }
    }

    @Test func reorderInOnHold() {
        var (board, a, b, _) = boardABC()
        board.move(a.id, to: .onHold, now: t0)
        board.move(b.id, to: .onHold, now: t0)
        do { let ok = board.reorder(b.id, to: 0); #expect(ok) }
        #expect(titles(board, .onHold) == ["B", "A"])
    }

    @Test func reorderNotAllowedInDone() {
        var (board, a, b, _) = boardABC()
        board.complete(a.id, now: t0)
        board.complete(b.id, now: t1)
        do { let ok = !board.reorder(a.id, to: 0); #expect(ok) }
        #expect(titles(board, .done) == ["B", "A"])
    }

    // MARK: Delete

    @Test(arguments: Stage.allCases)
    func deleteFromAnyStage(_ stage: Stage) {
        var (board, a, _, _) = boardABC()
        if stage != .todo { board.move(a.id, to: stage, now: t0) }
        do { let ok = board.delete(a.id)?.id == a.id; #expect(ok) }
        #expect(board.locate(a.id) == nil)
    }

    // MARK: Edit

    @Test func updateTitleTrims() {
        var (board, a, _, _) = boardABC()
        do { let ok = board.updateTitle(a.id, to: "  New title "); #expect(ok) }
        #expect(board.card(a.id)?.title == "New title")
    }

    @Test func updateTitleRejectsEmptyAndKeepsOld() {
        var (board, a, _, _) = boardABC()
        do { let ok = !board.updateTitle(a.id, to: "   "); #expect(ok) }
        #expect(board.card(a.id)?.title == "A")
    }

    @Test func updateNoteKeepsStageAndPosition() {
        var (board, _, b, _) = boardABC()
        do { let ok = board.updateNote(b.id, to: "details"); #expect(ok) }
        #expect(board.card(b.id)?.note == "details")
        #expect(board.card(b.id)?.hasNote == true)
        #expect(board.locate(b.id)?.index == 1)
    }

    // MARK: Invariants

    @Test func invariantsCatchBadBoards() {
        let card = Card(title: "X", createdAt: t0)
        #expect(!Board(todo: [card], onHold: [card]).invariantViolations.isEmpty) // duplicate id
        #expect(!Board(done: [card]).invariantViolations.isEmpty) // done without completedAt
        let completed = Card(title: "Y", createdAt: t0, completedAt: t1)
        #expect(!Board(todo: [completed]).invariantViolations.isEmpty) // completedAt outside done
        let blank = Card(title: " ", createdAt: t0)
        #expect(!Board(todo: [blank]).invariantViolations.isEmpty) // empty title
    }
}
