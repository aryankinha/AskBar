import Testing
import Foundation
@testable import AskBar

@MainActor
struct StreamParsingTests {
    @Test func ssePayloadIgnoresNonDataFields() {
        #expect(SSE.payload(from: "event: ping") == nil)
        #expect(SSE.payload(from: "data:") == nil)
        #expect(SSE.payload(from: "data: hello") == "hello")
        #expect(SSE.payload(from: "data:[DONE]") == "[DONE]")
    }

    @Test func claudeContentDeltaParses() throws {
        let line = #"data: {"type":"content_block_delta","delta":{"type":"text_delta","text":"Hello"}}"#
        #expect(try StreamParser.claudeText(from: line) == "Hello")
        #expect(try StreamParser.claudeText(from: "event: message_stop") == nil)
        #expect(try StreamParser.claudeText(from: "data: not-json") == nil)
    }

    @Test func claudeErrorEventThrows() {
        let line = #"data: {"type":"error","error":{"type":"overloaded_error","message":"Overloaded"}}"#
        do {
            _ = try StreamParser.claudeText(from: line)
            Issue.record("Expected a Claude error")
        } catch let error as StreamParserError {
            #expect(error.errorDescription?.contains("Overloaded") == true)
        } catch {
            Issue.record("Unexpected error type: \(error)")
        }
    }

    @Test func openAIContentDeltaAndDoneParse() throws {
        let line = #"data: {"choices":[{"delta":{"content":"Hi"}}]}"#
        #expect(try StreamParser.openAIText(from: line, provider: "OpenAI") == "Hi")
        #expect(try StreamParser.openAIText(from: "data: [DONE]", provider: "OpenAI") == nil)
        #expect(try StreamParser.openAIText(from: #"data: {"choices":[{"delta":{}}]}"#,
                                            provider: "OpenAI") == nil)
    }

    @Test func openAIErrorObjectThrows() {
        let line = #"data: {"error":{"message":"Rate limit reached","type":"rate_limit_error"}}"#
        do {
            _ = try StreamParser.openAIText(from: line, provider: "Groq")
            Issue.record("Expected a provider error")
        } catch let error as StreamParserError {
            #expect(error.errorDescription?.contains("Groq") == true)
            #expect(error.errorDescription?.contains("Rate limit reached") == true)
        } catch {
            Issue.record("Unexpected error type: \(error)")
        }
    }

    @Test func geminiJoinsPartsAndSkipsThoughts() throws {
        let line = #"data: {"candidates":[{"content":{"parts":[{"text":"A"},{"text":"B"}]}}]}"#
        #expect(try StreamParser.geminiText(from: line) == "AB")

        let thinking = #"data: {"candidates":[{"content":{"parts":[{"text":"hidden","thought":true},{"text":"visible"}]}}]}"#
        #expect(try StreamParser.geminiText(from: thinking) == "visible")
    }

    @Test func geminiStartupErrorThrows() {
        let line = #"data: {"error":{"code":400,"message":"API key not valid","status":"INVALID_ARGUMENT"}}"#
        do {
            _ = try StreamParser.geminiText(from: line)
            Issue.record("Expected a Gemini error")
        } catch let error as StreamParserError {
            #expect(error.errorDescription?.contains("API key not valid") == true)
        } catch {
            Issue.record("Unexpected error type: \(error)")
        }
    }

    @Test func geminiSafetyBlockThrows() {
        let line = #"data: {"candidates":[{"finishReason":"SAFETY","content":{"parts":[]}}]}"#
        do {
            _ = try StreamParser.geminiText(from: line)
            Issue.record("Expected a safety error")
        } catch let error as StreamParserError {
            #expect(error.errorDescription?.contains("SAFETY") == true)
        } catch {
            Issue.record("Unexpected error type: \(error)")
        }
    }
}
