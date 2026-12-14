import Foundation

/// What happens to a draft card on each way of leaving it (ui-design.md §5, decision #19).
public enum DraftOutcome: Equatable, Sendable {
    /// Save this title, then open a fresh draft for the next one.
    case saveAndContinue(String)
    /// Save this title and close the draft.
    case saveAndClose(String)
    /// Close the draft without saving anything.
    case close
}

public enum DraftRules {
    /// Enter: text → save and keep going; empty → close.
    public static func onEnter(_ text: String) -> DraftOutcome {
        TitleRule.clean(text).map { .saveAndContinue($0) } ?? .close
    }

    /// Clicking anywhere else: text → save (never lose a typed thought); empty → disappears.
    public static func onClickAway(_ text: String) -> DraftOutcome {
        TitleRule.clean(text).map { .saveAndClose($0) } ?? .close
    }

    /// Esc: always discard.
    public static func onEscape(_ text: String) -> DraftOutcome {
        .close
    }
}
