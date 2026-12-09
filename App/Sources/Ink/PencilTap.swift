import Foundation

enum InkTool: String, CaseIterable, Identifiable, Sendable {
    case pen, highlighter, eraser
    var id: String { rawValue }

    var label: String {
        switch self {
        case .pen: "Pen"
        case .highlighter: "Highlighter"
        case .eraser: "Eraser"
        }
    }

    var systemImage: String {
        switch self {
        case .pen: "pencil.tip"
        case .highlighter: "highlighter"
        case .eraser: "eraser"
        }
    }
}

/// The tool in hand and the one before it, so a double-tap can come back.
struct InkToolState: Equatable, Sendable {
    var current: InkTool
    var previous: InkTool

    static let start = InkToolState(current: .pen, previous: .pen)

    func choosing(_ tool: InkTool) -> InkToolState { self }  // stub
}

/// The person's double-tap setting (Settings › Apple Pencil), reduced to what this app can act on.
enum PencilTapPreference: Equatable, Sendable {
    case switchEraser, switchPrevious, ignore
    case other
}

enum PencilTap {
    static func after(_ state: InkToolState, preference: PencilTapPreference) -> InkToolState { state }  // stub
}
