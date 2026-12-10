import Foundation
import ScriptCore

/// Circle a scene with the Pencil and Claude says who wants what, what stands in the way, and what changed.
/// The answer is shown as a note in the margin beside the scene heading; it never selects or edits anything.
enum SceneXRay {
    struct Scene: Equatable {
        /// The line the note goes on: the scene heading, or the first line of an opening with no heading.
        var heading: Int
        var lines: Range<Int>
        var title: String
    }

    static let marker = "Claude X-ray"

    static let system = """
    You are a sharp script reader helping a screenwriter study a scene. Read the scene and answer in exactly three \
    short lines, plain text, no markdown:
    Wants: who drives the scene and what they want, concretely.
    Obstacle: what or who stands in their way.
    Change: what is different by the end of the scene (power, knowledge, relationship, or nothing, and say so).
    Keep it under 70 words. Quote a few words of the script only when it proves the point.
    """

    /// The scene containing the circled lines, judged by the first of them.
    static func scene(around lines: [Int], in document: ScriptDocument) -> Scene? {
        guard let first = lines.min(), document.lines.indices.contains(first) else { return nil }
        let scenes = document.scenes
        let index = ScriptCore.sceneIndex(for: first, in: scenes)
        let start = index >= 0 ? scenes[index].line : 0
        let end = scenes.first { $0.line > first && $0.line > start }?.line ?? document.lines.count
        guard let heading = (start..<end).first(where: { document.lines[$0].kind == .scene || (document.lines[$0].kind == .text && !document.lines[$0].text.trimmingCharacters(in: .whitespaces).isEmpty) }) else { return nil }
        let title = index >= 0 ? scenes[index].title : "OPENING"
        return Scene(heading: heading, lines: start..<end, title: title)
    }

    static func prompt(for scene: Scene, in document: ScriptDocument) -> String {
        "Script: \(document.title ?? "Untitled")\n\n" + ScriptCore.compact(document.lines, from: scene.lines.lowerBound, to: scene.lines.upperBound)
    }

    /// The note to save: the writer's own words stay first, and a newer X-ray replaces an older one.
    static func note(answer: String, for scene: Scene, in document: ScriptDocument, script: String, existing: ScriptNote?) -> ScriptNote? {
        let xray = marker + "\n" + answer.trimmingCharacters(in: .whitespacesAndNewlines)
        if var note = existing {
            let own = note.text.components(separatedBy: marker).first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            note.text = own.isEmpty ? xray : own + "\n\n" + xray
            return note
        }
        guard var note = ScriptNote(on: scene.heading, in: document, script: script, color: .blue) else { return nil }
        note.text = xray
        return note
    }

    static func ask(_ scene: Scene, in document: ScriptDocument) async throws -> String {
        try await ClaudeAPI.ask(prompt(for: scene, in: document), system: system, maxTokens: 400)
    }
}
