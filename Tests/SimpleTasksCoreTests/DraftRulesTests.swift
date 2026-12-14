import Testing
@testable import SimpleTasksCore

struct DraftRulesTests {
    @Test func enterWithTextSavesAndContinues() {
        #expect(DraftRules.onEnter("  Buy milk ") == .saveAndContinue("Buy milk"))
    }

    @Test func enterOnEmptyCloses() {
        #expect(DraftRules.onEnter("   ") == .close)
    }

    @Test func clickAwayWithTextSaves() {
        #expect(DraftRules.onClickAway("Call Anna") == .saveAndClose("Call Anna"))
    }

    @Test func clickAwayOnEmptyDisappears() {
        #expect(DraftRules.onClickAway("") == .close)
    }

    @Test func escapeAlwaysDiscards() {
        #expect(DraftRules.onEscape("half typed") == .close)
    }
}
