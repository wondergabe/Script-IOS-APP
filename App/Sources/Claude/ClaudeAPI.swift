import Foundation

/// Failures from asking Claude, worded for the writer. None of them carry the key.
enum ClaudeError: Error, Equatable, LocalizedError {
    case noKey
    case api(status: Int, kind: String, message: String)
    case unreadable(status: Int)

    var errorDescription: String? {
        switch self {
        case .noKey:
            "Add your Anthropic API key in Settings to use Claude."
        case let .api(status, kind, message):
            kind == "authentication_error"
                ? "Claude didn't accept the saved API key. Check it in Settings. (\(status))"
                : "Claude couldn't answer: \(message) (\(status))"
        case let .unreadable(status):
            "Claude sent a reply the app couldn't read. Try again. (\(status))"
        }
    }
}

/// The Messages API, as plain request building and reply parsing so it can be tested without a network.
/// API version 2026-10-21; the key goes in `Authorization: Bearer` as that version expects.
enum ClaudeAPI {
    static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    static let version = "2026-10-21"
    static let defaultModel = "claude-sonnet-5-5"

    private struct Body: Encodable {
        struct Message: Encodable { let role: String; let content: String }
        let model: String
        let max_tokens: Int
        let system: String?
        let messages: [Message]
    }

    static func request(apiKey: String, model: String, system: String, prompt: String, maxTokens: Int) throws -> URLRequest {
        var r = URLRequest(url: endpoint, timeoutInterval: 120)
        r.httpMethod = "POST"
        r.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        r.setValue(version, forHTTPHeaderField: "anthropic-version")
        r.setValue("application/json", forHTTPHeaderField: "content-type")
        let body = Body(model: model, max_tokens: maxTokens, system: system.isEmpty ? nil : system,
                        messages: [.init(role: "user", content: prompt)])
        r.httpBody = try JSONEncoder().encode(body)
        return r
    }

    private struct Reply: Decodable {
        struct Block: Decodable { let type: String; let text: String? }
        let content: [Block]
    }

    private struct ErrorReply: Decodable {
        struct Detail: Decodable { let type: String; let message: String }
        let error: Detail
    }

    /// The text of a reply, or the API's own error.
    static func replyText(status: Int, data: Data) throws -> String {
        if (200..<300).contains(status), let reply = try? JSONDecoder().decode(Reply.self, from: data) {
            return reply.content.filter { $0.type == "text" }.compactMap(\.text).joined()
        }
        if let e = try? JSONDecoder().decode(ErrorReply.self, from: data) {
            throw ClaudeError.api(status: status, kind: e.error.type, message: e.error.message)
        }
        throw ClaudeError.unreadable(status: status)
    }

    /// Sends one prompt using the key saved on this iPad.
    static func ask(_ prompt: String, system: String = "", model: String = defaultModel, maxTokens: Int = 1024,
                    keychain: KeychainStore = .anthropicKey, session: URLSession = .shared) async throws -> String {
        guard let key = try keychain.read() else { throw ClaudeError.noKey }
        let (data, response) = try await session.data(for: request(apiKey: key, model: model, system: system, prompt: prompt, maxTokens: maxTokens))
        return try replyText(status: (response as? HTTPURLResponse)?.statusCode ?? 0, data: data)
    }
}
