import Foundation

/// One task. See glossary.md → Card.
///
/// A card has no stage or position field: its stage is the list it's in,
/// and its position is its index in that list (data-model.md, decision #18).
public struct Card: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
    public var note: String
    public let createdAt: Date
    /// Set if and only if the card is in Done.
    public var completedAt: Date?
    /// Return date: only on cards in On Hold. On this day the card goes back to the top of To Do
    /// (decision #65). Nil means held until you move it.
    public var wakeAt: Day?
    /// The repeat rule that made this card (decision #67). Cleared if the rule is deleted.
    public var repeatID: UUID?
    /// The scheduled day this repeat card is for. Set if and only if `repeatID` is set.
    public var dueDate: Day?

    public init(id: UUID = UUID(), title: String, note: String = "", createdAt: Date, completedAt: Date? = nil, wakeAt: Day? = nil, repeatID: UUID? = nil, dueDate: Day? = nil) {
        self.id = id
        self.title = title
        self.note = note
        self.createdAt = createdAt
        self.completedAt = completedAt
        self.wakeAt = wakeAt
        self.repeatID = repeatID
        self.dueDate = dueDate
    }

    public var hasNote: Bool { !note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
}

/// The three lists a card can be in.
public enum Stage: String, CaseIterable, Codable, Sendable {
    case todo
    case onHold
    case done

    /// Whether the user can drag cards to reorder this stage. Done is always newest-completed first.
    public var isReorderable: Bool { self != .done }
}

extension Date {
    /// Timestamps are stored to the second (ISO 8601 in tasks.json), so a card reloaded from disk
    /// is identical to the one in memory.
    var wholeSeconds: Date { Date(timeIntervalSince1970: timeIntervalSince1970.rounded(.down)) }
}

/// Titles are one line, trimmed, never empty.
enum TitleRule {
    static func clean(_ raw: String) -> String? {
        let oneLine = raw
            .components(separatedBy: .newlines)
            .joined(separator: " ")
            .trimmingCharacters(in: .whitespaces)
        return oneLine.isEmpty ? nil : oneLine
    }
}
