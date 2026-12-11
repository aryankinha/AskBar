import Testing
import Foundation
@testable import AskBar

@Suite(.serialized)
@MainActor
struct AIProviderTests {
    @Test func everyProviderHasASelectableDefault() {
        #expect(AIProvider.allCases.count == 6)
        for provider in AIProvider.allCases {
            #expect(!provider.defaultModel.isEmpty)
            #expect(provider.availableModels.contains(provider.defaultModel),
                    "\(provider.displayName) default \(provider.defaultModel) must be in its picker")
            #expect(provider.apiKeyDefaultsKey.hasPrefix("apiKey_"))
            #expect(provider.selectedModelDefaultsKey.hasPrefix("selectedModel_"))
        }
    }

    @Test func selectedModelFallsBackForUnknownStoredValue() {
        let provider = AIProvider.openai
        let key = provider.selectedModelDefaultsKey
        let original = UserDefaults.standard.string(forKey: key)
        defer { restore(original, forKey: key) }

        UserDefaults.standard.set("retired-model-id", forKey: key)
        #expect(provider.selectedModel == provider.defaultModel)
    }

    @Test func selectedModelUsesSelectableStoredValue() {
        let provider = AIProvider.gemini
        let key = provider.selectedModelDefaultsKey
        let original = UserDefaults.standard.string(forKey: key)
        defer { restore(original, forKey: key) }

        let model = provider.availableModels[1]
        UserDefaults.standard.set(model, forKey: key)
        #expect(provider.selectedModel == model)
    }

    private func restore(_ value: String?, forKey key: String) {
        if let value {
            UserDefaults.standard.set(value, forKey: key)
        } else {
            UserDefaults.standard.removeObject(forKey: key)
        }
    }
}
