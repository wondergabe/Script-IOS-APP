import Foundation
import Security

struct KeychainStore: Sendable {
    let service: String
    let account: String

    static let anthropicKey = KeychainStore(service: "com.wondergabe.scriptstudy", account: "anthropic-api-key")

    enum Failure: Error, Equatable {
        case status(OSStatus)
        case unreadable
    }

    func read() throws -> String? { nil }  // stub
    func save(_ value: String) throws {}  // stub
    func delete() throws {}  // stub
}
