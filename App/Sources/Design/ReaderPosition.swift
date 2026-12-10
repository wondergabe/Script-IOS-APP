import ScriptCore

/// Words that tell the writer where they are: on the page indicator in the reader and on each card in the library.
enum ReaderPosition {
    /// The scene at the top of a page: the one its first line belongs to, or, on a page that opens before any
    /// heading (a title page), the first scene that starts on it. Nil if neither.
    static func scene(page: Int, firstLine: Int, scenes: [SceneHeading]) -> SceneHeading? {
        scenes.last { $0.line <= firstLine } ?? scenes.first { $0.page == page }
    }

    static func caption(page: Int, pageCount: Int) -> String {
        "Page \(page) of \(pageCount)"
    }

    static func summary(pages: Int, scenes: Int) -> String {
        let p = "\(pages) page\(pages == 1 ? "" : "s")"
        let s = scenes == 0 ? "no scenes" : "\(scenes) scene\(scenes == 1 ? "" : "s")"
        return "\(p) · \(s)"
    }
}

/// Whether Claude is set up, as the app shows it. Holds only the masked key, never the key itself.
enum ClaudeConnection: Equatable {
    case notConnected
    case connected(masked: String)

    init(savedKey: String?) {
        self = savedKey.map { .connected(masked: APIKey.masked($0)) } ?? .notConnected
    }

    /// Reads the Keychain. A Keychain error counts as not connected, and the Claude screen offers to save again.
    static func current(_ keychain: KeychainStore = .anthropicKey) -> ClaudeConnection {
        ClaudeConnection(savedKey: (try? keychain.read()) ?? nil)
    }

    var isConnected: Bool { self != .notConnected }
}
