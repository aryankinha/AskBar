//
//  SuggestionMode.swift
//  AskBar
//
//  The three on-demand assistance modes ported from Stealth's interaction
//  model, adapted to AskBar's existing provider layer and meeting context.
//

import Foundation

enum SuggestionMode: String, CaseIterable, Identifiable {
    case reply
    case recap
    case followUp

    var id: String { rawValue }

    var label: String {
        switch self {
        case .reply: return "Reply"
        case .recap: return "Recap"
        case .followUp: return "Follow-up"
        }
    }

    var systemImage: String {
        switch self {
        case .reply: return "bubble.left.and.bubble.right"
        case .recap: return "list.bullet.rectangle"
        case .followUp: return "questionmark.bubble"
        }
    }

    var hotkeyHint: String {
        switch self {
        case .reply: return "⌥⇧Space"
        case .recap: return "⌥⇧R"
        case .followUp: return "⌥⇧F"
        }
    }

    func userPrompt(latestUtterance: String) -> String {
        switch self {
        case .reply:
            let latest = latestUtterance.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !latest.isEmpty else {
                return "Based on the meeting so far, give me one natural, short reply I can say next."
            }
            return "The other person on the call just said: \"\(latest)\"\n\nGive me one natural, short reply I can say back."
        case .recap:
            return "Recap the meeting so far in 2-3 short bullets: decisions, open questions, and action items."
        case .followUp:
            return "Suggest one smart follow-up question I can ask next to keep the conversation moving. Output only the question."
        }
    }
}

extension Notification.Name {
    /// Posted by the status menu or a global suggestion hotkey. The object is a
    /// `SuggestionMode`.
    static let askBarSuggestionRequested = Notification.Name("askBarSuggestionRequested")
}
