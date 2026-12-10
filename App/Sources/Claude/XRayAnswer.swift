import Foundation

/// Lays out Claude's X-ray reply for the card beside the page: Wants, Obstacle and Change, each on its own.
/// It only arranges the text for display; nothing in the reply selects, edits or names anything in the script.
enum XRayAnswer {
    struct Part: Equatable {
        var label: String
        var text: String
    }

    static let labels = ["Wants", "Obstacle", "Change"]

    /// The reply split at its three labels. A reply in any other shape is shown whole, as one part.
    static func parts(of answer: String) -> [Part] {
        var parts: [Part] = []
        for raw in answer.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: .whitespaces)
            if line.isEmpty { continue }
            if let (label, rest) = labelled(line) {
                parts.append(Part(label: label, text: rest))
            } else if !parts.isEmpty {
                parts[parts.count - 1].text += (parts[parts.count - 1].text.isEmpty ? "" : " ") + line
            } else {
                parts.append(Part(label: "", text: line))
            }
        }
        if !parts.contains(where: { labels.contains($0.label) }) {
            let whole = answer.trimmingCharacters(in: .whitespacesAndNewlines)
            return whole.isEmpty ? [] : [Part(label: "Reading", text: whole)]
        }
        return parts.filter { !$0.label.isEmpty || !$0.text.isEmpty }
    }

    /// The X-ray part of a note, after the marker; nil if the note has none.
    static func answer(inNote text: String) -> String? {
        guard let range = text.range(of: SceneXRay.marker) else { return nil }
        let answer = text[range.upperBound...].trimmingCharacters(in: .whitespacesAndNewlines)
        return answer.isEmpty ? nil : answer
    }

    /// The writer's own words in a note, before any X-ray.
    static func ownWords(inNote text: String) -> String {
        (text.components(separatedBy: SceneXRay.marker).first ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// "Wants: …", "**Wants:** …", "- obstacle: …", "CHANGE - …" → ("Wants", "…").
    private static func labelled(_ line: String) -> (String, String)? {
        var s = line.replacingOccurrences(of: "*", with: "").replacingOccurrences(of: "_", with: " ")
        while let first = s.first, first == "-" || first == "•" || first == "#" || first == " " { s.removeFirst() }
        for label in labels where s.lowercased().hasPrefix(label.lowercased()) {
            var rest = s.dropFirst(label.count)
            guard let sep = rest.first(where: { !$0.isWhitespace }), sep == ":" || sep == "-" || sep == "–" || sep == "—" else { continue }
            rest = rest.drop { $0.isWhitespace || $0 == sep }
            return (label, rest.trimmingCharacters(in: .whitespaces))
        }
        return nil
    }
}
