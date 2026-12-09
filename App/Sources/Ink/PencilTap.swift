import Foundation

enum InkTool: String, CaseIterable, Identifiable, Sendable {
    case pen, highlighter, eraser, xray
    var id: String { rawValue }

    var label: String {
        switch self {
        case .pen: "Pen"
        case .highlighter: "Highlighter"
        case .eraser: "Eraser"
        case .xray: "Scene X-ray"
        }
    }

    var systemImage: String {
        switch self {
        case .pen: "pencil.tip"
        case .highlighter: "highlighter"
        case .eraser: "eraser"
        case .xray: "sparkle.magnifyingglass"
        }
    }
}

/// The pen's ink colour. Black, red and blue, as on paper notes and in the web app.
enum PenColor: String, CaseIterable, Identifiable, Sendable {
    case black, red, blue
    var id: String { rawValue }
    var label: String { rawValue.capitalized }
}

/// The tool in hand and the one before it, so a double-tap can come back.
struct InkToolState: Equatable, Sendable {
    var current: InkTool
    var previous: InkTool

    static let start = InkToolState(current: .pen, previous: .pen)

    func choosing(_ tool: InkTool) -> InkToolState {
        tool == current ? self : InkToolState(current: tool, previous: current)
    }
}

/// The person's double-tap setting (Settings › Apple Pencil), reduced to what this app can act on.
enum PencilTapPreference: Equatable, Sendable {
    case switchEraser, switchPrevious, ignore
    /// Show colour palette, ink attributes, a shortcut: nothing to show here, so the eraser toggle stands in.
    case other
}

enum PencilTap {
    /// What a double-tap does to the tools. Kept free of UIKit so it can be tested without a Pencil.
    static func after(_ state: InkToolState, preference: PencilTapPreference) -> InkToolState {
        switch preference {
        case .ignore:
            return state
        case .switchPrevious:
            return InkToolState(current: state.previous, previous: state.current)
        case .switchEraser, .other:
            if state.current == .eraser {
                let back = state.previous == .eraser ? InkTool.pen : state.previous
                return InkToolState(current: back, previous: .eraser)
            }
            return InkToolState(current: .eraser, previous: state.current)
        }
    }
}
