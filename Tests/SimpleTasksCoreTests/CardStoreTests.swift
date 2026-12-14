import Foundation
import Testing
@testable import SimpleTasksCore

@MainActor
struct CardStoreTests {
    let persistence: Persistence
    let undo: UndoManager

    init() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("SimpleTasksTests-\(UUID().uuidString)")
        persistence = Persistence(fileURL: dir.appendingPathComponent("tasks.json"))
        undo = UndoManager()
        undo.groupsByEvent = false // no run loop in tests; the store groups each action itself
    }

    func makeStore(saveDelay: Duration = .milliseconds(500)) -> CardStore {
        CardStore(persistence: persistence, undoManager: undo, saveDelay: saveDelay)
    }

    func todoTitles(_ store: CardStore) -> [String] { store.board.todo.map(\.title) }

    // MARK: Saving

    @Test func structuralChangesSaveImmediately() {
        let store = makeStore()
        let a = store.add(title: "A")!
        store.add(title: "B")
        store.complete(a.id)
        #expect(persistence.load().board == store.board)
        #expect(store.lastSaveError == nil)
    }

    @Test func dataSurvivesRelaunch() {
        let store = makeStore()
        store.add(title: "A")
        store.add(title: "B")
        let relaunched = makeStore()
        #expect(todoTitles(relaunched) == ["A", "B"])
    }

    @Test func noteTypingIsDebouncedThenSaved() async throws {
        let store = makeStore(saveDelay: .milliseconds(50))
        let a = store.add(title: "A")!
        store.updateNote(a.id, to: "h")
        store.updateNote(a.id, to: "he")
        store.updateNote(a.id, to: "hello")
        #expect(persistence.load().board.card(a.id)?.note == "") // not written yet
        try await Task.sleep(for: .milliseconds(200))
        #expect(persistence.load().board.card(a.id)?.note == "hello")
    }

    @Test func flushWritesPendingTyping() {
        let store = makeStore(saveDelay: .seconds(60))
        let a = store.add(title: "A")!
        store.updateTitle(a.id, to: "A renamed")
        store.flush()
        #expect(persistence.load().board.card(a.id)?.title == "A renamed")
    }

    @Test func rejectedChangesDontRegisterUndo() {
        let store = makeStore()
        #expect(store.add(title: "   ") == nil)
        #expect(!undo.canUndo)
    }

    // MARK: Undo / redo

    @Test func undoDeleteRestoresCardInPlace() {
        let store = makeStore()
        store.add(title: "A")
        let b = store.add(title: "B")!
        store.add(title: "C")
        store.delete(b.id)
        #expect(todoTitles(store) == ["A", "C"])
        #expect(undo.undoActionName == "Delete Task")

        undo.undo()
        #expect(todoTitles(store) == ["A", "B", "C"])
        #expect(persistence.load().board == store.board) // undo is saved too

        undo.redo()
        #expect(todoTitles(store) == ["A", "C"])
    }

    @Test func undoCompleteReopensWithoutTimestamp() {
        let store = makeStore()
        let a = store.add(title: "A")!
        store.complete(a.id)
        undo.undo()
        #expect(store.board.locate(a.id)?.stage == .todo)
        #expect(store.board.card(a.id)?.completedAt == nil)
    }

    @Test func undoReorderAndMove() {
        let store = makeStore()
        let a = store.add(title: "A")!
        store.add(title: "B")
        let c = store.add(title: "C")!
        store.reorder(c.id, to: 0)
        store.move(a.id, to: .onHold)
        #expect(todoTitles(store) == ["C", "B"])

        undo.undo() // move
        #expect(todoTitles(store) == ["C", "A", "B"])
        undo.undo() // reorder
        #expect(todoTitles(store) == ["A", "B", "C"])
        undo.undo() // add C
        undo.undo() // add B
        undo.undo() // add A
        #expect(store.board == Board())
        #expect(!undo.canUndo)
    }

    @Test func boardStaysValidThroughMixedActions() {
        let store = makeStore()
        var ids: [UUID] = []
        for i in 0..<10 { ids.append(store.add(title: "T\(i)")!.id) }
        store.complete(ids[0]); store.move(ids[1], to: .onHold); store.reorder(ids[5], to: 0)
        store.complete(ids[1]); store.reopen(ids[0]); store.delete(ids[2])
        undo.undo(); undo.undo(); undo.redo()
        #expect(store.board.invariantViolations.isEmpty)
        #expect(persistence.load().board == store.board)
    }
}
