import Testing
@testable import AskBar

@MainActor
struct SuggestionModeTests {
    @Test func everyModeHasLabelHotkeyAndIcon() {
        #expect(SuggestionMode.allCases.count == 3)
        for mode in SuggestionMode.allCases {
            #expect(!mode.label.isEmpty)
            #expect(!mode.hotkeyHint.isEmpty)
            #expect(!mode.systemImage.isEmpty)
            #expect(!mode.userPrompt(latestUtterance: "").isEmpty)
        }
    }

    @Test func replyQuotesTheLatestUtterance() {
        let prompt = SuggestionMode.reply.userPrompt(latestUtterance: "Can you ship this Friday?")
        #expect(prompt.contains("Can you ship this Friday?"))
        #expect(prompt.lowercased().contains("reply"))
    }

    @Test func replayWithoutUtteranceStillProducesAPrompt() {
        let prompt = SuggestionMode.reply.userPrompt(latestUtterance: "   ")
        #expect(!prompt.isEmpty)
        #expect(prompt.lowercased().contains("reply"))
    }

    @Test func recapAndFollowUpHaveDistinctInstructions() {
        let recap = SuggestionMode.recap.userPrompt(latestUtterance: "")
        let followUp = SuggestionMode.followUp.userPrompt(latestUtterance: "")
        #expect(recap.lowercased().contains("recap"))
        #expect(recap.lowercased().contains("bullet"))
        #expect(followUp.lowercased().contains("follow-up"))
        #expect(recap != followUp)
    }
}
