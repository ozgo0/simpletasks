import Foundation

/// All cards, as three ordered lists, plus the repeat rules that make new cards. A plain value: every rule in data-model.md → Transitions lives here.
///
/// Mutating methods return `false` (or `nil`) when the action isn't allowed or changes nothing,
/// so callers know whether to register undo and save.
public struct Board: Codable, Equatable, Sendable {
    public private(set) var todo: [Card]
    public private(set) var onHold: [Card]
    public private(set) var done: [Card]
    /// Repeat rules (decision #67). Not cards, not a stage.
    public private(set) var repeats: [RepeatRule]

    public init(todo: [Card] = [], onHold: [Card] = [], done: [Card] = [], repeats: [RepeatRule] = []) {
        self.todo = todo
        self.onHold = onHold
        self.done = done
        self.repeats = repeats
    }

    // MARK: Reading

    /// The first card in To Do: what the one-line strip shows.
    public var currentTask: Card? { todo.first }

    public func cards(in stage: Stage) -> [Card] {
        switch stage {
        case .todo: todo
        case .onHold: onHold
        case .done: done
        }
    }

    public func locate(_ id: UUID) -> (stage: Stage, index: Int)? {
        for stage in Stage.allCases {
            if let index = cards(in: stage).firstIndex(where: { $0.id == id }) {
                return (stage, index)
            }
        }
        return nil
    }

    public func card(_ id: UUID) -> Card? {
        guard let (stage, index) = locate(id) else { return nil }
        return cards(in: stage)[index]
    }

    // MARK: Transitions

    /// Add a new card to the bottom of To Do. Returns nil if the title is empty after trimming.
    @discardableResult
    /// New card in To Do: at the end, or at `index` (clamped) when given.
    public mutating func add(title: String, note: String = "", at index: Int? = nil, now: Date) -> Card? {
        guard let title = TitleRule.clean(title) else { return nil }
        let card = Card(title: title, note: note, createdAt: now.wholeSeconds)
        if let index {
            todo.insert(card, at: min(max(index, 0), todo.count))
        } else {
            todo.append(card)
        }
        return card
    }

    /// Check the checkbox: To Do or On Hold → top of Done.
    @discardableResult
    public mutating func complete(_ id: UUID, now: Date) -> Bool {
        guard let (stage, _) = locate(id), stage != .done else { return false }
        return move(id, to: .done, now: now)
    }

    /// Uncheck in Done → bottom of To Do.
    @discardableResult
    public mutating func reopen(_ id: UUID) -> Bool {
        guard let (stage, _) = locate(id), stage == .done else { return false }
        return move(id, to: .todo, now: Date()) // `now` is unused when leaving Done
    }

    /// Move between stages. Lands at the bottom of the target, except Done, where it lands on top.
    /// `completedAt` is set when entering Done and cleared when leaving it.
    /// The return date is always cleared: Move to On Hold holds with no date (decision #65).
    @discardableResult
    public mutating func move(_ id: UUID, to target: Stage, now: Date) -> Bool {
        guard let (source, index) = locate(id), source != target else { return false }
        var card = removeCard(at: index, from: source)
        card.wakeAt = nil
        switch target {
        case .done:
            card.completedAt = now.wholeSeconds
            done.insert(card, at: 0)
        case .todo:
            card.completedAt = nil
            todo.append(card)
        case .onHold:
            card.completedAt = nil
            onHold.append(card)
        }
        return true
    }

    /// Hold until `day`: To Do → bottom of On Hold with that return date; in On Hold, change the date
    /// in place. Rejected from Done, for today or earlier, or when nothing changes.
    @discardableResult
    public mutating func hold(_ id: UUID, until day: Day, today: Day) -> Bool {
        guard day > today, let (stage, index) = locate(id) else { return false }
        switch stage {
        case .todo:
            var card = todo.remove(at: index)
            card.wakeAt = day
            onHold.append(card)
            return true
        case .onHold:
            guard onHold[index].wakeAt != day else { return false }
            onHold[index].wakeAt = day
            return true
        case .done:
            return false
        }
    }

    /// Remove a held card's return date. It stays where it is in On Hold.
    @discardableResult
    public mutating func clearReturnDate(_ id: UUID) -> Bool {
        guard let (stage, index) = locate(id), stage == .onHold, onHold[index].wakeAt != nil else { return false }
        onHold[index].wakeAt = nil
        return true
    }

    /// Move every held card whose return date is `today` or earlier to the top of To Do,
    /// keeping their On Hold order. Returns the ids that moved, top first.
    @discardableResult
    public mutating func returnDueCards(today: Day) -> [UUID] {
        let due = onHold.filter { $0.wakeAt.map { $0 <= today } ?? false }
        guard !due.isEmpty else { return [] }
        let ids = Set(due.map(\.id))
        onHold.removeAll { ids.contains($0.id) }
        todo.insert(contentsOf: due.map { var card = $0; card.wakeAt = nil; return card }, at: 0)
        return due.map(\.id)
    }

    /// Drag within To Do or On Hold. `destination` is the final index of the card (clamped).
    @discardableResult
    public mutating func reorder(_ id: UUID, to destination: Int) -> Bool {
        guard let (stage, index) = locate(id), stage.isReorderable else { return false }
        var list = cards(in: stage)
        let target = min(max(destination, 0), list.count - 1)
        guard target != index else { return false }
        let card = list.remove(at: index)
        list.insert(card, at: target)
        setCards(list, in: stage)
        return true
    }

    /// Remove a card from any stage.
    @discardableResult
    public mutating func delete(_ id: UUID) -> Card? {
        guard let (stage, index) = locate(id) else { return nil }
        return removeCard(at: index, from: stage)
    }

    /// Change a card's title. Rejected (returns false) if the new title is empty: the old title stays.
    @discardableResult
    public mutating func updateTitle(_ id: UUID, to raw: String) -> Bool {
        guard let title = TitleRule.clean(raw) else { return false }
        return modify(id) { card in
            guard card.title != title else { return false }
            card.title = title
            return true
        }
    }

    @discardableResult
    public mutating func updateNote(_ id: UUID, to note: String) -> Bool {
        modify(id) { card in
            guard card.note != note else { return false }
            card.note = note
            return true
        }
    }

    // MARK: Repeats (data-model.md → Repeat rule)

    public func rule(_ id: UUID) -> RepeatRule? { repeats.first { $0.id == id } }

    /// Repeat rules, soonest next date first (ui-design.md §11).
    public var repeatsBySoonest: [RepeatRule] {
        repeats.enumerated()
            .sorted { ($0.element.nextDate, $0.offset) < ($1.element.nextDate, $1.offset) }
            .map(\.element)
    }

    /// A repeat card in To Do or On Hold is late when a newer card from its rule exists: its day is
    /// earlier than the rule's most recent scheduled day up to today (decision #69). Never stored.
    public func isLate(_ id: UUID, today: Day) -> Bool {
        guard let (stage, index) = locate(id), stage != .done else { return false }
        let card = cards(in: stage)[index]
        guard let ruleID = card.repeatID, let due = card.dueDate, let rule = rule(ruleID),
              let latest = rule.lastOccurrence(onOrBefore: today) else { return false }
        return due < latest
    }

    /// For every rule, make one card per scheduled day up to `today` (also missed days) at the top of
    /// To Do, newest day on top, and move each rule's `nextDate` on. Returns the new cards' ids, top first.
    @discardableResult
    public mutating func makeRepeatCards(today: Day, now: Date) -> [UUID] {
        var made: [Card] = []
        for i in repeats.indices {
            while repeats[i].nextDate <= today {
                let rule = repeats[i]
                made.append(Card(title: rule.title, note: rule.note, createdAt: now.wholeSeconds,
                                 repeatID: rule.id, dueDate: rule.nextDate))
                repeats[i].nextDate = rule.firstOccurrence(onOrAfter: rule.nextDate.plainAdding(days: 1))
            }
        }
        guard !made.isEmpty else { return [] }
        let ordered = made.enumerated()
            .sorted { ($1.element.dueDate!, $0.offset) < ($0.element.dueDate!, $1.offset) }
            .map(\.element)
        todo.insert(contentsOf: ordered, at: 0)
        return ordered.map(\.id)
    }

    /// Add a rule. Its first card is made by `makeRepeatCards` (at once if the first day is today).
    /// Returns nil for an empty title or `every` below 1.
    @discardableResult
    public mutating func addRule(title: String, note: String = "", schedule: RepeatRule.Schedule, today: Day, now: Date) -> RepeatRule? {
        guard let title = TitleRule.clean(title), schedule.every >= 1 else { return nil }
        var rule = RepeatRule(title: title, note: note, every: schedule.every, unit: schedule.unit,
                              startDate: schedule.startDate, dayOfMonth: schedule.dayOfMonth,
                              nextDate: schedule.startDate, createdAt: now.wholeSeconds)
        rule.nextDate = rule.firstOccurrence(onOrAfter: today)
        repeats.append(rule)
        return rule
    }

    /// Right-click → Repeat…: a rule from a card's title and note. The card stays where it is and
    /// becomes the rule's card for today; the rule's next card comes on the next scheduled day after today.
    @discardableResult
    public mutating func makeRepeat(fromCard id: UUID, schedule: RepeatRule.Schedule, today: Day, now: Date) -> RepeatRule? {
        guard schedule.every >= 1, let (stage, index) = locate(id), stage != .done else { return nil }
        let card = cards(in: stage)[index]
        guard card.repeatID == nil else { return nil }
        var rule = RepeatRule(title: card.title, note: card.note, every: schedule.every, unit: schedule.unit,
                              startDate: schedule.startDate, dayOfMonth: schedule.dayOfMonth,
                              nextDate: schedule.startDate, createdAt: now.wholeSeconds)
        rule.nextDate = rule.firstOccurrence(onOrAfter: today.plainAdding(days: 1))
        repeats.append(rule)
        var list = cards(in: stage)
        list[index].repeatID = rule.id
        list[index].dueDate = today
        setCards(list, in: stage)
        return rule
    }

    /// Change a rule. Only future cards change. A new schedule starts on its first day after today.
    @discardableResult
    public mutating func updateRule(_ id: UUID, title: String, note: String, schedule: RepeatRule.Schedule, today: Day) -> Bool {
        guard let title = TitleRule.clean(title), schedule.every >= 1,
              let i = repeats.firstIndex(where: { $0.id == id }) else { return false }
        var rule = repeats[i]
        rule.title = title
        rule.note = note
        if rule.schedule != schedule {
            rule.every = schedule.every
            rule.unit = schedule.unit
            rule.startDate = schedule.startDate
            rule.dayOfMonth = schedule.dayOfMonth
            rule.nextDate = rule.firstOccurrence(onOrAfter: today.plainAdding(days: 1))
        }
        guard rule != repeats[i] else { return false }
        repeats[i] = rule
        return true
    }

    /// Delete a rule. Its cards stay, as normal cards.
    @discardableResult
    public mutating func deleteRule(_ id: UUID) -> Bool {
        guard let i = repeats.firstIndex(where: { $0.id == id }) else { return false }
        repeats.remove(at: i)
        for stage in Stage.allCases {
            var list = cards(in: stage)
            for j in list.indices where list[j].repeatID == id {
                list[j].repeatID = nil
                list[j].dueDate = nil
            }
            setCards(list, in: stage)
        }
        return true
    }

    // MARK: Invariants

    /// Problems with this board, if any (data-model.md → Rules). Empty means valid.
    public var invariantViolations: [String] {
        var problems: [String] = []
        var seen = Set<UUID>()
        for stage in Stage.allCases {
            for card in cards(in: stage) {
                if !seen.insert(card.id).inserted { problems.append("duplicate id \(card.id)") }
                if TitleRule.clean(card.title) == nil { problems.append("empty title \(card.id)") }
                if (stage == .done) != (card.completedAt != nil) {
                    problems.append("completedAt mismatch for \(card.id) in \(stage)")
                }
                if card.wakeAt != nil && stage != .onHold {
                    problems.append("wakeAt outside On Hold for \(card.id) in \(stage)")
                }
                if (card.repeatID == nil) != (card.dueDate == nil) {
                    problems.append("repeatID/dueDate mismatch for \(card.id)")
                }
                if let ruleID = card.repeatID, rule(ruleID) == nil {
                    problems.append("card \(card.id) points to a missing rule")
                }
            }
        }
        for rule in repeats {
            if !seen.insert(rule.id).inserted { problems.append("duplicate id \(rule.id)") }
            if TitleRule.clean(rule.title) == nil { problems.append("empty rule title \(rule.id)") }
            if rule.every < 1 { problems.append("rule \(rule.id) every < 1") }
            if !rule.isScheduled(rule.nextDate) { problems.append("rule \(rule.id) nextDate not scheduled") }
        }
        return problems
    }

    // MARK: Private

    private mutating func removeCard(at index: Int, from stage: Stage) -> Card {
        switch stage {
        case .todo: todo.remove(at: index)
        case .onHold: onHold.remove(at: index)
        case .done: done.remove(at: index)
        }
    }

    private mutating func setCards(_ list: [Card], in stage: Stage) {
        switch stage {
        case .todo: todo = list
        case .onHold: onHold = list
        case .done: done = list
        }
    }

    private mutating func modify(_ id: UUID, _ change: (inout Card) -> Bool) -> Bool {
        guard let (stage, index) = locate(id) else { return false }
        var list = cards(in: stage)
        guard change(&list[index]) else { return false }
        setCards(list, in: stage)
        return true
    }
}
