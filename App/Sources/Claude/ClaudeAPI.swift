import Foundation

enum ClaudeError: Error, Equatable, LocalizedError {
    case noKey
    case api(status: Int, kind: String, message: String)
    case unreadable(status: Int)
    var errorDescription: String? { nil }  // stub
}

enum ClaudeAPI {
    static let endpoint = URL(string: "https://api.anthropic.com/v1/messages")!
    static let defaultModel = "claude-sonnet-5-5"

    static func request(apiKey: String, model: String, system: String, prompt: String, maxTokens: Int) throws -> URLRequest {
        URLRequest(url: endpoint)  // stub
    }

    static func replyText(status: Int, data: Data) throws -> String { "" }  // stub

    static func ask(_ prompt: String, system: String = "", model: String = defaultModel, maxTokens: Int = 1024,
                    keychain: KeychainStore = .anthropicKey, session: URLSession = .shared) async throws -> String { "" }  // stub
}
