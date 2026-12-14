import Foundation
import Testing
@testable import SimpleTasksCore

/// Repeat rules: data-model.md → Repeat rule, decisions #67–#69.
struct RepeatScheduleTests {
    func d(_ y: Int, _ m: Int, _ day: Int) -> Day { Day(year: y, month: m, day: day) }
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    func rule(_ every: Int, _ unit: RepeatUnit, from start: Day, dayOfMonth: Int? = nil) -> RepeatRule {
        RepeatRule(title: "R", every: every, unit: unit, startDate: start, dayOfMonth: dayOfMonth, nextDate: start, createdAt: t0)
    }

    @Test func everyThreeDays() {
        let r = rule(3, .day, from: d(2026, 12, 10))
        #expect((0..<4).map(r.occurrence) == [d(2026, 12, 10), d(2026, 12, 13), d(2026, 12, 16), d(2026, 12, 19)])
        #expect(r.firstOccurrence(onOrAfter: d(2026, 12, 14)) == d(2026, 12, 16))
        #expect(r.firstOccurrence(onOrAfter: d(2026, 12, 13)) == d(2026, 12, 13))
        #expect(r.firstOccurrence(onOrAfter: d(2026, 12, 1)) == d(2026, 12, 10))
        #expect(r.lastOccurrence(onOrBefore: d(2026, 12, 15)) == d(2026, 12, 13))
        #expect(r.lastOccurrence(onOrBefore: d(2026, 12, 9)) == nil)
    }

    @Test func everyMondayAcrossYearEnd() {
        let r = rule(1, .week, from: d(2026, 12, 14)) // a Monday
        #expect(d(2026, 12, 14).weekday == 2)
        #expect(r.firstOccurrence(onOrAfter: d(2026, 12, 30)) == d(2027, 1, 4))
        #expect(r.isScheduled(d(2027, 3, 29)))   // across the DST change
        #expect(!r.isScheduled(d(2027, 3, 30)))
        #expect(r.scheduleText.hasPrefix("Every "))
    }

    @Test func everyTwoWeeks() {
        let r = rule(2, .week, from: d(2026, 12, 14))
        #expect(r.isScheduled(d(2026, 12, 28)))
        #expect(!r.isScheduled(d(2026, 12, 21)))
    }

    @Test func monthlyOnThe31stUsesLastDayOfShortMonths() {
        let r = rule(1, .month, from: d(2027, 1, 31))
        #expect((0..<4).map(r.occurrence) == [d(2027, 1, 31), d(2027, 2, 28), d(2027, 3, 31), d(2027, 4, 30)])
        // Started on a short day, it still keeps the 31st.
        let fromNov = rule(1, .month, from: d(2026, 11, 30), dayOfMonth: 31)
        #expect(fromNov.occurrence(1) == d(2026, 12, 31))
        #expect(fromNov.isScheduled(d(2026, 12, 31)))
    }

    @Test func everyThreeMonthsAcrossYears() {
        let r = rule(3, .month, from: d(2026, 11, 15))
        #expect(r.occurrence(1) == d(2027, 2, 15))
        #expect(r.occurrence(4) == d(2027, 11, 15))
        #expect(r.lastOccurrence(onOrBefore: d(2027, 5, 14)) == d(2027, 2, 15))
    }

    @Test func firstDayFromTheForm() {
        let thu = d(2026, 12, 10)
        #expect(RepeatRule.firstDay(unit: .day, today: thu) == thu)
        #expect(RepeatRule.firstDay(unit: .week, weekday: 2, today: thu) == d(2026, 12, 14))
        #expect(RepeatRule.firstDay(unit: .week, weekday: 5, today: thu) == thu)
        #expect(RepeatRule.firstDay(unit: .month, dayOfMonth: 1, today: thu) == d(2027, 1, 1))
        #expect(RepeatRule.firstDay(unit: .month, dayOfMonth: 10, today: thu) == thu)
        #expect(RepeatRule.firstDay(unit: .month, dayOfMonth: 31, today: d(2026, 11, 5)) == d(2026, 11, 30))
    }
}

struct RepeatBoardTests {
    func d(_ y: Int, _ m: Int, _ day: Int) -> Day { Day(year: y, month: m, day: day) }
    let t0 = Date(timeIntervalSince1970: 1_800_000_000)
    let mon14 = Day(year: 2026, month: 12, day: 14)
    var weekly: RepeatRule.Schedule { .init(every: 1, unit: .week, startDate: mon14) }

    func titles(_ board: Board, _ stage: Stage) -> [String] { board.cards(in: stage).map(\.title) }

    @Test func addRuleBeforeStartMakesNothingYet() throws {
        var board = Board()
        let _v1 = board.addRule(title: " Weekly report ", schedule: weekly, today: d(2026, 12, 10), now: t0)
        let rule = try #require(_v1)
        #expect(rule.title == "Weekly report")
        #expect(rule.nextDate == mon14)
        let _v2 = board.makeRepeatCards(today: d(2026, 12, 10), now: t0)
        #expect(_v2.isEmpty)
        #expect(board.todo.isEmpty)
        #expect(board.invariantViolations.isEmpty)
    }

    @Test func cardAppearsOnItsDayAtTopOfToDo() throws {
        var board = Board()
        board.add(title: "X", now: t0)
        let _v3 = board.addRule(title: "Weekly report", note: "Send to team", schedule: weekly, today: d(2026, 12, 10), now: t0)
        let rule = try #require(_v3)
        let made = board.makeRepeatCards(today: mon14, now: t0)
        #expect(made.count == 1)
        #expect(titles(board, .todo) == ["Weekly report", "X"])
        let card = board.todo[0]
        #expect(card.note == "Send to team")
        #expect(card.repeatID == rule.id)
        #expect(card.dueDate == mon14)
        #expect(board.rule(rule.id)?.nextDate == d(2026, 12, 21))
        let _v4 = board.makeRepeatCards(today: mon14, now: t0)
        #expect(_v4.isEmpty) // only once per day
        #expect(board.invariantViolations.isEmpty)
    }

    @Test func addRuleStartingTodayIsDueAtOnce() {
        var board = Board()
        board.addRule(title: "Daily", schedule: .init(every: 1, unit: .day, startDate: mon14), today: mon14, now: t0)
        let _v5 = board.makeRepeatCards(today: mon14, now: t0)
        #expect(_v5.count == 1)
    }

    @Test func scheduleNeverMovesWhenCompletedLate() throws {
        var board = Board()
        let _v6 = board.addRule(title: "Weekly report", schedule: weekly, today: mon14, now: t0)
        try #require(_v6)
        let first = board.makeRepeatCards(today: mon14, now: t0)[0]
        board.complete(first, now: t0) // done on Wednesday
        let _v7 = board.makeRepeatCards(today: d(2026, 12, 16), now: t0)
        #expect(_v7.isEmpty)
        let next = board.makeRepeatCards(today: d(2026, 12, 21), now: t0)
        #expect(board.card(next[0])?.dueDate == d(2026, 12, 21))
        #expect(board.card(first)?.repeatID != nil) // the done card keeps its link
    }

    @Test func newCardEvenWhenOldOneIsOpenAndOldOneIsLate() throws {
        var board = Board()
        let _v8 = board.addRule(title: "Weekly report", schedule: weekly, today: mon14, now: t0)
        try #require(_v8)
        let old = board.makeRepeatCards(today: mon14, now: t0)[0]
        board.add(title: "X", now: t0)
        #expect(!board.isLate(old, today: d(2026, 12, 20)))
        let new = board.makeRepeatCards(today: d(2026, 12, 21), now: t0)[0]
        #expect(titles(board, .todo) == ["Weekly report", "Weekly report", "X"])
        #expect(board.todo[0].id == new)
        #expect(board.isLate(old, today: d(2026, 12, 21)))
        #expect(!board.isLate(new, today: d(2026, 12, 21)))
        // Late also in On Hold, never in Done.
        board.move(old, to: .onHold, now: t0)
        #expect(board.isLate(old, today: d(2026, 12, 21)))
        board.complete(old, now: t0)
        #expect(!board.isLate(old, today: d(2026, 12, 21)))
    }

    @Test func oneCardPerMissedDayNewestOnTop() throws {
        var board = Board()
        let _v9 = board.addRule(title: "Weekly", schedule: weekly, today: mon14, now: t0)
        try #require(_v9)
        let _v10 = board.addRule(title: "Daily", schedule: .init(every: 1, unit: .day, startDate: d(2027, 1, 3)), today: mon14, now: t0)
        try #require(_v10)
        // Mac off from Dec 13 until Jan 4: Mondays Dec 14, 21, 28, Jan 4 and dailies Jan 3, 4.
        let made = board.makeRepeatCards(today: d(2027, 1, 4), now: t0)
        #expect(made.count == 6)
        #expect(board.todo.map { $0.dueDate! } == [d(2027, 1, 4), d(2027, 1, 4), d(2027, 1, 3), d(2026, 12, 28), d(2026, 12, 21), mon14])
        #expect(titles(board, .todo).prefix(2) == ["Weekly", "Daily"]) // same day: rule order
        let late = board.todo.filter { board.isLate($0.id, today: d(2027, 1, 4)) }.map(\.dueDate!)
        #expect(late == [d(2027, 1, 3), d(2026, 12, 28), d(2026, 12, 21), mon14])
        #expect(board.invariantViolations.isEmpty)
    }

    @Test func makeRepeatFromCard() throws {
        var board = Board()
        let card = board.add(title: "Water plants", note: "Balcony too", now: t0)!
        let wed = d(2026, 12, 16)
        let _v11 = board.makeRepeat(fromCard: card.id, schedule: .init(every: 3, unit: .day, startDate: wed), today: wed, now: t0)
        let rule = try #require(_v11)
        #expect(rule.title == "Water plants")
        #expect(rule.note == "Balcony too")
        #expect(rule.nextDate == d(2026, 12, 19))
        #expect(board.card(card.id)?.repeatID == rule.id)
        #expect(board.card(card.id)?.dueDate == wed)
        #expect(titles(board, .todo) == ["Water plants"])
        let _v12 = board.makeRepeat(fromCard: card.id, schedule: .init(every: 1, unit: .day, startDate: wed), today: wed, now: t0)
        #expect(_v12 == nil)
        #expect(board.invariantViolations.isEmpty)
    }

    @Test func makeRepeatOffScheduleDayThenLateAfterNextDay() throws {
        var board = Board()
        let card = board.add(title: "Report", now: t0)!
        let wed = d(2026, 12, 16)
        let _v13 = board.makeRepeat(fromCard: card.id, schedule: .init(every: 1, unit: .week, startDate: d(2026, 12, 21)), today: wed, now: t0)
        try #require(_v13)
        #expect(!board.isLate(card.id, today: wed))
        board.makeRepeatCards(today: d(2026, 12, 21), now: t0)
        #expect(board.isLate(card.id, today: d(2026, 12, 21)))
    }

    @Test func makeRepeatRejectedInDone() {
        var board = Board()
        let card = board.add(title: "A", now: t0)!
        board.complete(card.id, now: t0)
        let _v14 = board.makeRepeat(fromCard: card.id, schedule: weekly, today: mon14, now: t0)
        #expect(_v14 == nil)
        #expect(board.repeats.isEmpty)
    }

    @Test func updateRuleChangesFutureOnly() throws {
        var board = Board()
        let _v15 = board.addRule(title: "Weekly", schedule: weekly, today: mon14, now: t0)
        let rule = try #require(_v15)
        let card = board.makeRepeatCards(today: mon14, now: t0)[0]
        // Title only: next date stays.
        let _v16 = board.updateRule(rule.id, title: "Weekly report", note: "", schedule: weekly, today: d(2026, 12, 15))
        #expect(_v16)
        #expect(board.rule(rule.id)?.nextDate == d(2026, 12, 21))
        #expect(board.card(card)?.title == "Weekly")
        // New schedule: first new day after today.
        let fridays = RepeatRule.Schedule(every: 1, unit: .week, startDate: d(2026, 12, 18))
        let _v17 = board.updateRule(rule.id, title: "Weekly report", note: "", schedule: fridays, today: d(2026, 12, 15))
        #expect(_v17)
        #expect(board.rule(rule.id)?.nextDate == d(2026, 12, 18))
        let _v18 = board.updateRule(rule.id, title: "  ", note: "", schedule: fridays, today: d(2026, 12, 15))
        #expect(!_v18)
        let _v19 = board.updateRule(rule.id, title: "Weekly report", note: "", schedule: fridays, today: d(2026, 12, 15))
        #expect(!_v19) // no change
        #expect(board.invariantViolations.isEmpty)
    }

    @Test func deleteRuleKeepsCardsAsNormalCards() throws {
        var board = Board()
        let _v20 = board.addRule(title: "Weekly", schedule: weekly, today: mon14, now: t0)
        let rule = try #require(_v20)
        let a = board.makeRepeatCards(today: mon14, now: t0)[0]
        board.complete(a, now: t0)
        let b = board.makeRepeatCards(today: d(2026, 12, 21), now: t0)[0]
        let _v21 = board.deleteRule(rule.id)
        #expect(_v21)
        #expect(board.repeats.isEmpty)
        #expect(board.card(a)?.repeatID == nil && board.card(a)?.dueDate == nil)
        #expect(board.card(b)?.repeatID == nil)
        let _v22 = board.makeRepeatCards(today: d(2027, 1, 30), now: t0)
        #expect(_v22.isEmpty)
        #expect(board.invariantViolations.isEmpty)
    }

    @Test func invariantsCatchBrokenRepeats() {
        let orphan = Card(title: "A", createdAt: t0, repeatID: UUID(), dueDate: mon14)
        #expect(!Board(todo: [orphan]).invariantViolations.isEmpty)
        let half = Card(title: "A", createdAt: t0, repeatID: nil, dueDate: mon14)
        #expect(!Board(todo: [half]).invariantViolations.isEmpty)
        let offSchedule = RepeatRule(title: "R", every: 1, unit: .week, startDate: mon14, nextDate: d(2026, 12, 15), createdAt: t0)
        #expect(!Board(repeats: [offSchedule]).invariantViolations.isEmpty)
    }

    @Test func soonestFirst() throws {
        var board = Board()
        let _v23 = board.addRule(title: "Later", schedule: .init(every: 1, unit: .month, startDate: d(2027, 1, 1)), today: mon14, now: t0)
        try #require(_v23)
        let _v24 = board.addRule(title: "Sooner", schedule: weekly, today: mon14, now: t0)
        try #require(_v24)
        #expect(board.repeatsBySoonest.map(\.title) == ["Sooner", "Later"])
    }
}

@MainActor
struct RepeatStoreTests {
    let persistence: Persistence
    let undo: UndoManager

    init() {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("SimpleTasksTests-\(UUID().uuidString)")
        persistence = Persistence(fileURL: dir.appendingPathComponent("tasks.json"))
        undo = UndoManager()
        undo.groupsByEvent = false
    }

    final class Clock: @unchecked Sendable {
        var now: Date
        init(_ now: Date) { self.now = now }
    }

    var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Amsterdam")!
        return cal
    }

    func at(_ day: Day, hour: Int = 9) -> Date {
        calendar.date(byAdding: .hour, value: hour, to: day.startDate(in: calendar))!
    }

    func makeStore(_ clock: Clock) -> CardStore {
        CardStore(persistence: persistence, undoManager: undo, now: { clock.now }, calendar: calendar)
    }

    let mon14 = Day(year: 2026, month: 12, day: 14)

    @Test func addRuleOnItsDayMakesCardAndUndoRemovesBoth() throws {
        let store = makeStore(Clock(at(mon14)))
        let rule = try #require(store.addRule(title: "Daily", schedule: .init(every: 1, unit: .day, startDate: mon14)))
        #expect(store.board.todo.first?.repeatID == rule.id)
        undo.undo()
        #expect(store.board.repeats.isEmpty && store.board.todo.isEmpty)
    }

    @Test func rulesSurviveRelaunchAndCardsComeOnTheDay() throws {
        let clock = Clock(at(Day(year: 2026, month: 12, day: 10)))
        let store = makeStore(clock)
        try #require(store.addRule(title: "Weekly", schedule: .init(every: 1, unit: .week, startDate: mon14)))
        clock.now = at(mon14, hour: 0).addingTimeInterval(1)
        let relaunched = makeStore(clock)
        #expect(relaunched.board.repeats.count == 1)
        #expect(relaunched.makeRepeatCards().count == 1)
        #expect(!undo.canUndo)
        #expect(persistence.load().board == relaunched.board)
    }

    @Test func deleteRuleIsUndoable() throws {
        let store = makeStore(Clock(at(mon14)))
        let rule = try #require(store.addRule(title: "Daily", schedule: .init(every: 1, unit: .day, startDate: mon14)))
        #expect(store.deleteRule(rule.id))
        #expect(store.board.todo.first?.repeatID == nil)
        undo.undo()
        #expect(store.board.todo.first?.repeatID == rule.id)
    }
}
