import Foundation

/// Placeholder API so the tests compile; every function is implemented in the next commit.
public enum ScriptCore {
    public static func fromText(_ text: String, name: String) -> ScriptDocument { ScriptDocument(lines: [], scenes: [], maxColumns: 0) }
    public static func fromBlocks(_ blocks: [Block]) -> ScriptDocument { ScriptDocument(lines: [], scenes: [], maxColumns: 0) }
    public static func fountainBlocks(_ text: String) -> [Block] { [] }
    public static func toFountain(_ blocks: [Block], title: String?) -> String { "" }
    public static func toFDX(_ blocks: [Block], title: String?) -> String { "" }
    public static func characters(_ lines: [ScriptLine], scenes: [SceneHeading]) -> [CastMember] { [] }
    public static func search(_ lines: [ScriptLine], _ query: String, limit: Int = 300) -> [SearchHit] { [] }
    public static func tableRead(_ lines: [ScriptLine], from: Int, to: Int) -> [ReadPart] { [] }
    public static func sceneIndex(for line: Int, in scenes: [SceneHeading]) -> Int { -2 }
    public static func compact(_ lines: [ScriptLine], from: Int, to: Int, sceneNumbers: [Int: Int]? = nil) -> String { "" }
}
