import Foundation

/// One printed line of a screenplay page, as the reader shows it.
public struct ScriptLine: Equatable, Codable, Sendable {
    public enum Kind: String, Codable, Sendable { case page = "pg", pageNumber = "pgnum", blank, scene, text }
    public var kind: Kind
    /// The line's text with its screenplay indentation kept as leading spaces.
    public var text: String
    /// 1-based page number.
    public var page: Int
    /// Index of the editor element this line came from, when the script was written in the app.
    public var block: Int?

    public init(_ kind: Kind, _ text: String, page: Int, block: Int? = nil) {
        self.kind = kind; self.text = text; self.page = page; self.block = block
    }
}

public struct SceneHeading: Equatable, Codable, Sendable {
    /// Scene number as shown to the writer; 0 for an opening before the first heading.
    public var number: Int
    /// Index into `ScriptDocument.lines` of the heading line.
    public var line: Int
    public var title: String
    public var page: Int
    public init(number: Int, line: Int, title: String, page: Int) {
        self.number = number; self.line = line; self.title = title; self.page = page
    }
}

public struct ScriptDocument: Equatable, Sendable {
    public var lines: [ScriptLine]
    public var scenes: [SceneHeading]
    public var maxColumns: Int
    public var title: String?
    public var pageCount: Int { lines.last?.page ?? 0 }
    public init(lines: [ScriptLine], scenes: [SceneHeading], maxColumns: Int, title: String? = nil) {
        self.lines = lines; self.scenes = scenes; self.maxColumns = maxColumns; self.title = title
    }
}

/// A screenplay element in the writing editor.
public enum ElementType: String, Codable, CaseIterable, Sendable {
    case scene, action, character, parenthetical = "paren", dialogue, transition
}

public struct Block: Equatable, Codable, Sendable {
    public var type: ElementType
    public var text: String
    public init(_ type: ElementType, _ text: String) { self.type = type; self.text = text }
}

public struct Speech: Equatable, Sendable {
    /// Index of the character cue line.
    public var line: Int
    public var text: String
}

/// A speaking part. (Not named `Character`, which would hide Swift's own type inside this module.)
public struct CastMember: Equatable, Sendable {
    public var name: String
    public var speeches: [Speech]
    /// Indices into the scene list where this character speaks.
    public var scenes: Set<Int>
    public var words: Int
}

public struct SearchHit: Equatable, Sendable {
    public var line: Int
    public var text: String
}

/// One spoken part of a table read.
public struct ReadPart: Equatable, Sendable {
    public static let heading = "HEADING"
    public static let action = "ACTION"
    /// A character name, or `ReadPart.heading` / `ReadPart.action` for the narrator.
    public var who: String
    public var text: String
    public var line: Int
}
