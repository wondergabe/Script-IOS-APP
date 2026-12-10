import ScriptCore

/// The producer's breakdown of a script: for each scene, its length in eighths of a page, interior or exterior,
/// location, time of day, and who speaks in it.
enum SceneBreakdown {
    /// A scene heading split the way a stripboard reads it.
    struct Heading: Equatable {
        enum Light: Equatable { case day, night, unknown }
        var setting: String
        var location: String
        var time: String

        init(_ title: String) {
            var rest = title.trimmingCharacters(in: .whitespaces)
            setting = ""
            let prefixes = ["INT./EXT.", "EXT./INT.", "INT/EXT.", "I/E.", "INT.", "EXT.", "EST."]
            if let p = prefixes.first(where: { rest.uppercased().hasPrefix($0) }) {
                setting = p
                rest = String(rest.dropFirst(p.count)).trimmingCharacters(in: .whitespaces)
            }
            if let dash = rest.range(of: " - ", options: .backwards) {
                location = String(rest[..<dash.lowerBound]).trimmingCharacters(in: .whitespaces)
                time = String(rest[dash.upperBound...]).trimmingCharacters(in: .whitespaces)
            } else {
                location = rest
                time = ""
            }
        }

        var light: Light {
            let t = time.uppercased()
            if ["NIGHT", "DUSK", "EVENING", "MIDNIGHT", "TWILIGHT"].contains(where: t.contains) { return .night }
            if ["DAY", "MORNING", "AFTERNOON", "DAWN", "SUNRISE", "NOON", "SUNSET"].contains(where: t.contains) { return .day }
            return .unknown
        }
    }

    struct Row: Identifiable, Equatable {
        var scene: SceneHeading
        var heading: Heading
        var eighths: Int
        var cast: [String]
        var id: Int { scene.line }
    }

    /// Printed lines on a full page, as `ScriptCore` lays them out.
    static let linesPerPage = 54

    /// A scene's length to the nearest eighth of a page; even a single line counts as an eighth.
    static func eighths(lines: Int) -> Int { max(1, Int((Double(lines) * 8 / Double(linesPerPage)).rounded())) }

    /// "3/8", "1", "1 3/8": eighths are never reduced, as on a stripboard.
    static func pageLength(_ eighths: Int) -> String {
        let whole = eighths / 8, part = eighths % 8
        switch (whole, part) {
        case (0, _): return "\(part)/8"
        case (_, 0): return "\(whole)"
        default: return "\(whole) \(part)/8"
        }
    }

    static func rows(for document: ScriptDocument) -> [Row] {
        let scenes = document.scenes
        var cast = Array(repeating: [String](), count: scenes.count)
        for member in ScriptCore.characters(document.lines, scenes: scenes) {
            for s in member.scenes.sorted() where s < cast.count { cast[s].append(member.name) }
        }
        return scenes.enumerated().map { i, scene in
            let end = i + 1 < scenes.count ? scenes[i + 1].line : document.lines.count
            // Trailing blanks belong to the gap before the next scene, not to this one.
            var body = document.lines[scene.line..<end].filter { $0.kind != .page && $0.kind != .pageNumber }
            while body.last?.kind == .blank { body.removeLast() }
            return Row(scene: scene, heading: Heading(scene.title), eighths: eighths(lines: body.count), cast: cast[i])
        }
    }

    static func totalLength(_ rows: [Row]) -> String { pageLength(rows.reduce(0) { $0 + $1.eighths }) }

    static func csv(_ rows: [Row]) -> String {
        func field(_ s: String) -> String {
            s.contains(where: { ",\"\n".contains($0) }) ? "\"" + s.replacingOccurrences(of: "\"", with: "\"\"") + "\"" : s
        }
        let header = "Scene,Page,Length,Int/Ext,Location,Time,Cast"
        let body = rows.map { r in
            [r.scene.number == 0 ? "" : "\(r.scene.number)", "\(r.scene.page)", pageLength(r.eighths),
             r.heading.setting, r.heading.location, r.heading.time, r.cast.joined(separator: ", ")].map(field).joined(separator: ",")
        }
        return ([header] + body).joined(separator: "\n") + "\n"
    }
}
