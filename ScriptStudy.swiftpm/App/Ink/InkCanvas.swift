import PencilKit
import SwiftUI

/// A transparent PencilKit layer over one script page. Pencil draws; a finger scrolls the script
/// unless finger drawing is turned on.
struct InkCanvas: UIViewRepresentable {
    @Binding var drawing: PKDrawing
    var tool: InkTool
    var fingerDraws: Bool

    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.isScrollEnabled = false
        canvas.drawing = drawing
        canvas.delegate = context.coordinator
        apply(to: canvas)
        return canvas
    }

    func updateUIView(_ canvas: PKCanvasView, context: Context) {
        context.coordinator.parent = self
        // Saved ink can arrive after the page is on screen; show it rather than drawing over it.
        if canvas.drawing != drawing { canvas.drawing = drawing }
        apply(to: canvas)
    }

    private func apply(to canvas: PKCanvasView) {
        canvas.tool = Self.pencilKitTool(for: tool)
        canvas.drawingPolicy = fingerDraws ? .anyInput : .pencilOnly
    }

    static func pencilKitTool(for tool: InkTool) -> PKTool {
        switch tool {
        case .pen: return PKInkingTool(.pen, color: .systemRed, width: 2)
        case .highlighter: return PKInkingTool(.marker, color: .systemYellow, width: 14)
        case .eraser: return PKEraserTool(.vector)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, PKCanvasViewDelegate {
        var parent: InkCanvas
        init(parent: InkCanvas) { self.parent = parent }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            parent.drawing = canvasView.drawing
        }
    }
}
