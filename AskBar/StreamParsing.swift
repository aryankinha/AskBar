//
//  StreamParsing.swift
//  AskBar
//
//  Pure parsing helpers shared by the streaming provider implementations.
//  Keeping them separate makes error handling and event framing testable
//  without making network requests.
//

import Foundation

enum StreamParserError: LocalizedError, Equatable {
    case providerError(provider: String, message: String)

    var errorDescription: String? {
        switch self {
        case .providerError(let provider, let message):
            return "\(provider) error: \(message)"
        }
    }
}

enum SSE {
    /// Returns the payload of a `data:` line, or nil for other SSE fields.
    static func payload(from line: String) -> String? {
        guard line.hasPrefix("data:") else { return nil }
        let payload = line.dropFirst(5).trimmingCharacters(in: .whitespaces)
        return payload.isEmpty ? nil : payload
    }

    static func jsonObject(from payload: String) -> [String: Any]? {
        guard let data = payload.data(using: .utf8) else { return nil }
        return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
    }
}

enum StreamParser {
    static func claudeText(from line: String) throws -> String? {
        guard let payload = SSE.payload(from: line),
              let object = SSE.jsonObject(from: payload) else {
            return nil
        }

        if object["type"] as? String == "error" || object["error"] != nil {
            throw StreamParserError.providerError(
                provider: "Claude",
                message: errorMessage(in: object) ?? "The provider returned an error."
            )
        }

        guard object["type"] as? String == "content_block_delta",
              let delta = object["delta"] as? [String: Any],
              let text = delta["text"] as? String else {
            return nil
        }
        return text
    }

    static func openAIText(from line: String, provider: String) throws -> String? {
        guard let payload = SSE.payload(from: line), payload != "[DONE]",
              let object = SSE.jsonObject(from: payload) else {
            return nil
        }

        if object["error"] != nil {
            throw StreamParserError.providerError(
                provider: provider,
                message: errorMessage(in: object) ?? "The provider returned an error."
            )
        }

        guard let choices = object["choices"] as? [[String: Any]],
              let first = choices.first,
              let delta = first["delta"] as? [String: Any],
              let content = delta["content"] as? String else {
            return nil
        }
        return content
    }

    static func geminiText(from line: String) throws -> String? {
        guard let payload = SSE.payload(from: line),
              let object = SSE.jsonObject(from: payload) else {
            return nil
        }

        if object["error"] != nil {
            throw StreamParserError.providerError(
                provider: "Gemini",
                message: errorMessage(in: object) ?? "The provider returned an error."
            )
        }

        if let feedback = object["promptFeedback"] as? [String: Any],
           let blockReason = feedback["blockReason"] as? String {
            throw StreamParserError.providerError(
                provider: "Gemini",
                message: "The prompt was blocked (\(blockReason))."
            )
        }

        guard let candidates = object["candidates"] as? [[String: Any]],
              let first = candidates.first,
              let content = first["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else {
            return nil
        }

        let texts = parts.compactMap { part -> String? in
            // Never surface hidden reasoning as answer text.
            guard part["thought"] as? Bool != true else { return nil }
            return part["text"] as? String
        }

        if let finishReason = first["finishReason"] as? String,
           ["SAFETY", "RECITATION", "BLOCKLIST", "PROHIBITED_CONTENT", "SPII"].contains(finishReason),
           texts.isEmpty {
            throw StreamParserError.providerError(
                provider: "Gemini",
                message: "The response was blocked (\(finishReason))."
            )
        }

        return texts.isEmpty ? nil : texts.joined()
    }

    private static func errorMessage(in object: [String: Any]) -> String? {
        if let error = object["error"] as? [String: Any] {
            return error["message"] as? String ?? error["type"] as? String
        }
        if let error = object["error"] as? String {
            return error
        }
        return nil
    }
}
