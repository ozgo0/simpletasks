import Foundation

/// How often a repeat rule makes a card.
public enum RepeatUnit: String, Codable, CaseIterable, Sendable {
    case day, week, month
}

/// A schedule that makes a new card on each scheduled day (glossary.md → Repeat rule, decision #67).
///
/// A rule is not a card: it is never in To Do, On Hold or Done. **The schedule never moves**
/// (decision #68): completing a card early or late doesn't change the next date.
public struct RepeatRule: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
    public var note: String
    /// 1 or more.
    public var every: Int
    public var unit: RepeatUnit
    /// The first scheduled day. Fixes the weekday for `week`.
    public var startDate: Day
    /// For `month` only: the day of the month (1–31). In a shorter month, the last day is used.
    /// Kept apart from `startDate`, which may itself be a shortened day (e.g. Nov 30 for "the 31st").
    public var dayOfMonth: Int?
    /// The next day this rule will make a card. Always a scheduled day.
    public var nextDate: Day
    public let createdAt: Date

    public init(
        id: UUID = UUID(), title: String, note: String = "", every: Int, unit: RepeatUnit,
        startDate: Day, dayOfMonth: Int? = nil, nextDate: Day, createdAt: Date
    ) {
        self.id = id
        self.title = title
        self.note = note
        self.every = every
        self.unit = unit
        self.startDate = startDate
        self.dayOfMonth = unit == .month ? (dayOfMonth ?? startDate.day) : nil
        self.nextDate = nextDate
        self.createdAt = createdAt
    }

    /// The schedule part of the rule, for comparing edits.
    public struct Schedule: Equatable, Sendable {
        public var every: Int
        public var unit: RepeatUnit
        public var startDate: Day
        public var dayOfMonth: Int?

        public init(every: Int, unit: RepeatUnit, startDate: Day, dayOfMonth: Int? = nil) {
            self.every = every
            self.unit = unit
            self.startDate = startDate
            self.dayOfMonth = unit == .month ? (dayOfMonth ?? startDate.day) : nil
        }
    }

    public var schedule: Schedule {
        Schedule(every: every, unit: unit, startDate: startDate, dayOfMonth: dayOfMonth)
    }

    // MARK: Scheduled days

    /// The `k`-th scheduled day (0 = `startDate`).
    public func occurrence(_ k: Int) -> Day {
        switch unit {
        case .day: return startDate.plainAdding(days: k * every)
        case .week: return startDate.plainAdding(days: k * every * 7)
        case .month:
            let total = (startDate.month - 1) + k * every
            let year = startDate.year + Int((Double(total) / 12).rounded(.down))
            let month = ((total % 12) + 12) % 12 + 1
            let day = min(dayOfMonth ?? startDate.day, Day.daysIn(year: year, month: month))
            return Day(year: year, month: month, day: day)
        }
    }

    /// Index of the last scheduled day on or before `day`; -1 if `day` is before `startDate`.
    private func index(onOrBefore day: Day) -> Int {
        guard day >= startDate else { return -1 }
        var k: Int
        switch unit {
        case .day: k = startDate.days(to: day) / every
        case .week: k = startDate.days(to: day) / (every * 7)
        case .month: k = ((day.year - startDate.year) * 12 + day.month - startDate.month) / every
        }
        while k > 0 && occurrence(k) > day { k -= 1 }
        while occurrence(k + 1) <= day { k += 1 }
        return k
    }

    /// The most recent scheduled day that is `day` or earlier.
    public func lastOccurrence(onOrBefore day: Day) -> Day? {
        let k = index(onOrBefore: day)
        return k < 0 ? nil : occurrence(k)
    }

    /// The first scheduled day that is `day` or later.
    public func firstOccurrence(onOrAfter day: Day) -> Day {
        let k = index(onOrBefore: day)
        if k >= 0, occurrence(k) == day { return day }
        return occurrence(k + 1)
    }

    public func isScheduled(_ day: Day) -> Bool { lastOccurrence(onOrBefore: day) == day }

    // MARK: Building a schedule from the form

    /// The first scheduled day for the repeat form's fields (ui-design.md §11 → Repeat form):
    /// - days: `starting` (default today)
    /// - weeks: the first `weekday` (1 = Sunday … 7 = Saturday) that is today or later
    /// - months: the first `dayOfMonth` that is today or later (last day of a shorter month)
    public static func firstDay(unit: RepeatUnit, starting: Day? = nil, weekday: Int? = nil, dayOfMonth: Int? = nil, today: Day) -> Day {
        switch unit {
        case .day:
            return starting ?? today
        case .week:
            let target = weekday ?? today.weekday
            return today.plainAdding(days: (target - today.weekday + 7) % 7)
        case .month:
            let wanted = dayOfMonth ?? today.day
            var year = today.year, month = today.month
            while true {
                let day = Day(year: year, month: month, day: min(wanted, Day.daysIn(year: year, month: month)))
                if day >= today { return day }
                month += 1
                if month > 12 { month = 1; year += 1 }
            }
        }
    }

    /// Short words for the Repeats tab: "Every day", "Every 3 days", "Every Monday",
    /// "Every 2 weeks, Monday", "Monthly, 1st", "Every 3 months, 15th".
    public var scheduleText: String {
        switch unit {
        case .day:
            return every == 1 ? "Every day" : "Every \(every) days"
        case .week:
            let name = Day.weekdayNames[startDate.weekday - 1]
            return every == 1 ? "Every \(name)" : "Every \(every) weeks, \(name)"
        case .month:
            let day = Day.ordinal(dayOfMonth ?? startDate.day)
            return every == 1 ? "Monthly, \(day)" : "Every \(every) months, \(day)"
        }
    }
}

// MARK: - Plain calendar math on days

extension Day {
    /// Gregorian, UTC: day arithmetic for schedules, untouched by time zones and daylight saving.
    static let gregorian: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    func plainAdding(days count: Int) -> Day {
        adding(days: count, calendar: Self.gregorian)
    }

    /// Whole days from this day to `other` (negative if `other` is earlier).
    func days(to other: Day) -> Int {
        Self.gregorian.dateComponents([.day], from: startDate(in: Self.gregorian), to: other.startDate(in: Self.gregorian)).day!
    }

    /// 1 = Sunday … 7 = Saturday.
    public var weekday: Int { Self.gregorian.component(.weekday, from: startDate(in: Self.gregorian)) }

    static func daysIn(year: Int, month: Int) -> Int {
        let date = gregorian.date(from: DateComponents(year: year, month: month, day: 1))!
        return gregorian.range(of: .day, in: .month, for: date)!.count
    }

    /// Weekday names, Sunday first, in the user's language.
    public static var weekdayNames: [String] { Calendar.current.standaloneWeekdaySymbols }

    /// "1st", "2nd", "15th", in the user's language.
    public static func ordinal(_ n: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .ordinal
        return formatter.string(from: NSNumber(value: n)) ?? "\(n)"
    }
}
