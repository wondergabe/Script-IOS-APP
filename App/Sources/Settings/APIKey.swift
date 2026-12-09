import Foundation

enum APIKey {
    static let minimumLength = 20
    static func normalized(_ input: String) -> String? { nil }  // stub
    static func masked(_ key: String) -> String { "" }  // stub
}
