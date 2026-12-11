import Testing
import Foundation
@testable import AskBar

@Suite(.serialized)
@MainActor
struct APIKeyStoreTests {
    @Test func keychainRoundTrip() {
        let service = "com.aryankinha.AskBar.tests.\(UUID().uuidString)"
        let store = KeychainStore(service: service)
        let account = "apiKey_test"
        defer { store.delete(account: account) }

        #expect(store.read(account: account) == nil)
        #expect(store.write("sk-test-123", account: account))
        #expect(store.read(account: account) == "sk-test-123")
        #expect(store.write("sk-test-456", account: account))
        #expect(store.read(account: account) == "sk-test-456")
        #expect(store.delete(account: account))
        #expect(store.read(account: account) == nil)
    }

    @Test func legacyUserDefaultsKeyIsMigratedAndTrimmed() throws {
        let suite = "AskBarTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        let store = KeychainStore(service: "com.aryankinha.AskBar.tests.\(UUID().uuidString)")
        let account = AIProvider.claude.apiKeyDefaultsKey
        defer {
            defaults.removePersistentDomain(forName: suite)
            store.delete(account: account)
        }

        defaults.set("  sk-legacy\n", forKey: account)
        let resolver = APIKeyResolver(keychain: store, defaults: defaults)

        #expect(resolver.key(for: .claude) == "sk-legacy")
        #expect(defaults.string(forKey: account) == nil)
        #expect(store.read(account: account) == "sk-legacy")
    }

    @Test func setKeyTrimsAndEmptyValueDeletes() throws {
        let suite = "AskBarTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        let store = KeychainStore(service: "com.aryankinha.AskBar.tests.\(UUID().uuidString)")
        let account = AIProvider.groq.apiKeyDefaultsKey
        defer {
            defaults.removePersistentDomain(forName: suite)
            store.delete(account: account)
        }

        let resolver = APIKeyResolver(keychain: store, defaults: defaults)
        #expect(resolver.setKey("  sk-new\n", for: .groq))
        #expect(resolver.key(for: .groq) == "sk-new")

        #expect(!resolver.setKey("   ", for: .groq))
        #expect(resolver.key(for: .groq) == nil)
        #expect(store.read(account: account) == nil)
    }
}
