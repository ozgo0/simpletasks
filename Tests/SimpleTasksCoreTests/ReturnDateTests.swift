import Foundation
import Testing
@testable import SimpleTasksCore

/// Hold until / return date: data-model.md → Transitions, decisions #65, #66.
struct ReturnDateTests {
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    let today = Day(year: 2026, month: 12, day: 10)
    var tomorrow: Day { Day(year: 2026, month: 12, day: 11) }
    var nextWeek: Day { Day(year: 2026, month: 12, day: 17) }

    func boardABC() -> (Board, Card, Card, Card) {
        var board = Board()
        let a = board.add(title: "A", now: t0)!
        let b = board.add(title: "B", now: t0)!
        let c = board.add(title: "C", now: t0)!
        return (board, a, b, c)
    }

    func titles(_ board: Board, _ stage: Stage) -> [String] { board.cards(in: stage).map(\.title) }

    // MARK: Day

    @Test func dayOrderAndArithmetic() {
        #expect(today < tomorrow)
        #expect(today.adding(days: 1) == tomorrow)
        #expect(Day(year: 2026, month: 12, day: 31).adding(days: 1) == Day(year: 2027, month: 1, day: 1))
        #expect(today.description == "2026-12-10")
    }

    @Test func dayFromDateUsesCalendarTimeZone() {
        // 2027-01-15T08:00:00Z is still Jan 14 in Honolulu (UTC-10).
        let instant = Date(timeIntervalSince1970: 1_800_000_000)
        var utc = Calendar(identifier: .gregorian); utc.timeZone = TimeZone(identifier: "UTC")!
        var la = Calendar(identifier: .gregorian); la.timeZone = TimeZone(identifier: "Pacific/Honolulu")!
        #expect(Day(instant, calendar: utc) == Day(year: 2027, month: 1, day: 15))
        #expect(Day(instant, calendar: la) == Day(year: 2027, month: 1, day: 14))
    }

    // MARK: Hold until

    @Test func holdFromToDoGoesToBottomOfOnHoldWithDate() {
        var (board, a, b, _) = boardABC()
        board.move(b.id, to: .onHold, now: t0)
        do { let r = board.hold(a.id, until: nextWeek, today: today); #expect(r) }
        #expect(titles(board, .todo) == ["C"])
        #expect(titles(board, .onHold) == ["B", "A"])
        #expect(board.card(a.id)?.wakeAt == nextWeek)
        #expect(board.card(b.id)?.wakeAt == nil)
        #expect(board.invariantViolations.isEmpty)
    }

    @Test func holdInOnHoldChangesDateInPlace() {
        var (board, a, b, _) = boardABC()
        board.move(a.id, to: .onHold, now: t0)
        board.move(b.id, to: .onHold, now: t0)
        do { let r = board.hold(a.id, until: tomorrow, today: today); #expect(r) }
        #expect(titles(board, .onHold) == ["A", "B"])
        do { let r = board.hold(a.id, until: nextWeek, today: today); #expect(r) }
        #expect(board.card(a.id)?.wakeAt == nextWeek)
        do { let r = board.hold(a.id, until: nextWeek, today: today); #expect(!r) } // nothing changes
    }

    @Test func holdRejectsTodayOrEarlierAndDone() {
        var (board, a, b, _) = boardABC()
        do { let r = board.hold(a.id, until: today, today: today); #expect(!r) }
        do { let r = board.hold(a.id, until: today.adding(days: -1), today: today); #expect(!r) }
        board.complete(b.id, now: t0)
        do { let r = board.hold(b.id, until: tomorrow, today: today); #expect(!r) }
        #expect(titles(board, .todo) == ["A", "C"])
    }

    @Test func clearReturnDateKeepsPlace() {
        var (board, a, b, _) = boardABC()
        board.hold(a.id, until: nextWeek, today: today)
        board.hold(b.id, until: nextWeek, today: today)
        do { let r = board.clearReturnDate(a.id); #expect(r) }
        #expect(titles(board, .onHold) == ["A", "B"])
        #expect(board.card(a.id)?.wakeAt == nil)
        do { let r = board.clearReturnDate(a.id); #expect(!r) }
    }

    @Test func movingOutOfOrIntoOnHoldClearsDate() {
        var (board, a, b, c) = boardABC()
        board.hold(a.id, until: nextWeek, today: today)
        board.hold(b.id, until: nextWeek, today: today)
        board.hold(c.id, until: nextWeek, today: today)
        board.move(a.id, to: .todo, now: t0)
        board.complete(b.id, now: t0)
        #expect(board.card(a.id)?.wakeAt == nil)
        #expect(board.card(b.id)?.wakeAt == nil)
        // Done → On Hold by drag: no date.
        board.move(b.id, to: .onHold, now: t0)
        #expect(board.card(b.id)?.wakeAt == nil)
        #expect(board.invariantViolations.isEmpty)
    }

    @Test func reorderKeepsDate() {
        var (board, a, b, _) = boardABC()
        board.hold(a.id, until: nextWeek, today: today)
        board.move(b.id, to: .onHold, now: t0)
        board.reorder(a.id, to: 1)
        #expect(titles(board, .onHold) == ["B", "A"])
        #expect(board.card(a.id)?.wakeAt == nextWeek)
    }

    // MARK: Return

    @Test func dueCardsReturnToTopOfToDoInOnHoldOrder() {
        var board = Board()
        let x = board.add(title: "X", now: t0)!
        let a = board.add(title: "A", now: t0)!
        let b = board.add(title: "B", now: t0)!
        let c = board.add(title: "C", now: t0)!
        let d = board.add(title: "D", now: t0)!
        board.hold(a.id, until: tomorrow, today: today)
        board.move(b.id, to: .onHold, now: t0)              // no date: stays
        board.hold(c.id, until: nextWeek, today: today)     // not yet
        board.hold(d.id, until: tomorrow, today: today)

        do { let r = board.returnDueCards(today: today); #expect(r.isEmpty) }

        let moved = board.returnDueCards(today: tomorrow)
        #expect(moved == [a.id, d.id])
        #expect(titles(board, .todo) == ["A", "D", "X"])
        #expect(board.currentTask?.id == a.id)
        #expect(titles(board, .onHold) == ["B", "C"])
        #expect(board.card(a.id)?.wakeAt == nil)
        #expect(board.card(x.id) != nil)
        #expect(board.invariantViolations.isEmpty)
    }

    @Test func overdueCardsReturnAfterMacWasOff() {
        var (board, a, _, _) = boardABC()
        board.hold(a.id, until: tomorrow, today: today)
        do { let r = board.returnDueCards(today: nextWeek); #expect(r == [a.id]) }
        #expect(board.currentTask?.id == a.id)
    }

    @Test func wakeAtOutsideOnHoldIsAViolation() {
        let card = Card(title: "A", createdAt: t0, wakeAt: today)
        #expect(!Board(todo: [card]).invariantViolations.isEmpty)
        #expect(Board(onHold: [card]).invariantViolations.isEmpty)
    }
}

@MainActor
struct ReturnDateStoreTests {
    let persistence: Persistence
    let undo: UndoManager
    let calendar: Calendar

    init() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("SimpleTasksTests-\(UUID().uuidString)")
        persistence = Persistence(fileURL: dir.appendingPathComponent("tasks.json"))
        undo = UndoManager()
        undo.groupsByEvent = false
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        calendar = cal
    }

    /// A store whose clock is whatever `clock.now` says.
    func makeStore(_ clock: Clock) -> CardStore {
        CardStore(persistence: persistence, undoManager: undo, now: { clock.now }, calendar: calendar)
    }

    final class Clock: @unchecked Sendable {
        var now: Date
        init(_ now: Date) { self.now = now }
    }

    func date(_ day: Day, hour: Int) -> Date {
        calendar.date(byAdding: .hour, value: hour, to: day.startDate(in: calendar))!
    }

    let dec10 = Day(year: 2026, month: 12, day: 10)
    let dec11 = Day(year: 2026, month: 12, day: 11)

    @Test func holdIsUndoableAndSaved() {
        let clock = Clock(date(dec10, hour: 15))
        let store = makeStore(clock)
        let a = store.add(title: "A")!
        #expect(store.hold(a.id, until: dec11))
        #expect(persistence.load().board.card(a.id)?.wakeAt == dec11)
        undo.undo()
        #expect(store.board.todo.map(\.id) == [a.id])
        undo.redo()
        #expect(store.board.card(a.id)?.wakeAt == dec11)
        #expect(store.clearReturnDate(a.id))
        undo.undo()
        #expect(store.board.card(a.id)?.wakeAt == dec11)
    }

    @Test func returnsAtStartOfDayAndClearsUndo() {
        let clock = Clock(date(dec10, hour: 23))
        let store = makeStore(clock)
        store.add(title: "X")
        let a = store.add(title: "A")!
        store.hold(a.id, until: dec11)
        #expect(store.returnDueCards().isEmpty)
        #expect(undo.canUndo)

        clock.now = date(dec11, hour: 0).addingTimeInterval(1)
        #expect(store.returnDueCards() == [a.id])
        #expect(store.board.currentTask?.id == a.id)
        #expect(!undo.canUndo)
        #expect(persistence.load().board == store.board)
    }

    @Test func returnsWhenAppStartsLate() {
        let clock = Clock(date(dec10, hour: 9))
        let store = makeStore(clock)
        let a = store.add(title: "A")!
        store.hold(a.id, until: dec11)
        clock.now = date(Day(year: 2026, month: 12, day: 20), hour: 9)
        let relaunched = makeStore(clock)
        #expect(relaunched.returnDueCards() == [a.id])
    }

    @Test func version1FileLoadsAndSavesAsVersion2() throws {
        let v1 = """
        {"version":1,"todo":[{"id":"8F2C1E4A-0000-0000-0000-000000000001","title":"A","note":"","createdAt":"2026-12-10T09:12:00Z"}],
         "onHold":[],"done":[]}
        """
        try FileManager.default.createDirectory(at: persistence.fileURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(v1.utf8).write(to: persistence.fileURL)
        let store = makeStore(Clock(date(dec10, hour: 9)))
        #expect(store.board.todo.map(\.title) == ["A"])
        store.hold(store.board.todo[0].id, until: dec11)
        let text = try String(contentsOf: persistence.fileURL, encoding: .utf8)
        #expect(text.contains("\"version\" : 2"))
        #expect(text.contains("\"wakeAt\" : \"2026-12-11\""))
    }
}
