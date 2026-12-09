import Foundation

/// Checks on a pasted Anthropic API key. The format isn't validated beyond this: the API is the authority,
/// and a wrong key comes back as a clear authentication error.
enum APIKey {
    static let minimumLength = 20

    /// The key ready to store, or nil if the paste can't be a key.
    static func normalized(_ input: String) -> String? {
        let key = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard key.count >= minimumLength, !key.contains(where: \.isWhitespace) else { return nil }
        return key
    }

    /// Enough to recognise which key is saved without showing it.
    static func masked(_ key: String) -> String {
        key.count > 8 ? "•••• " + key.suffix(4) : "••••"
    }
}
