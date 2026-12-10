import PencilKit
import SwiftUI

/// A transparent PencilKit layer over one script page. Pencil draws; a finger scrolls the script
/// unless finger drawing is turned on.
struct InkCanvas: UIViewRepresentable {
    @Binding var drawing: PKDrawing
    var tool: InkTool
    var pen: PenColor = .red
    var fingerDraws: Bool
    /// A finger held on the page (only while a finger scrolls rather than draws), at a point in page coordinates.
    var onFingerHold: ((CGPoint) -> Void)? = nil
    /// With the X-ray tool, a finished stroke is taken off the page and its bounds reported (page coordinates).
    var onCircle: ((CGRect) -> Void)? = nil
    /// With the highlighter, a finished swipe is likewise taken off the page and reported, to be snapped to words.
    var onSwipe: ((CGRect) -> Void)? = nil
    /// With the eraser, each point it passes over (page coordinates), so highlights under it can be removed too.
    var onErase: ((CGPoint) -> Void)? = nil
    /// Where the Pencil hovers above the page (page coordinates), or nil once it lifts away. Pencil only, and only
    /// when the writer has Settings › Apple Pencil › Show Hover Tool Preview on.
    var onHover: ((CGPoint?) -> Void)? = nil

    func makeUIView(context: Context) -> PKCanvasView {
        let canvas = PKCanvasView()
        canvas.backgroundColor = .clear
        canvas.isOpaque = false
        canvas.isScrollEnabled = false
        canvas.drawing = drawing
        canvas.delegate = context.coordinator
        let hold = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.held(_:)))
        hold.allowedTouchTypes = [NSNumber(value: UITouch.TouchType.direct.rawValue)]
        hold.minimumPressDuration = 0.45
        hold.delegate = context.coordinator
        canvas.addGestureRecognizer(hold)
        context.coordinator.hold = hold
        // PencilKit's eraser only sees ink. Its own drawing recognizer claims every Pencil touch, so a second
        // recognizer never fires on the page; listen to PencilKit's instead, to lift highlights under the eraser.
        canvas.drawingGestureRecognizer.addTarget(context.coordinator, action: #selector(Coordinator.erasing(_:)))
        // Hover never claims a touch, so it can't take anything from the Pencil's drawing.
        let hover = UIHoverGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.hovered(_:)))
        hover.delegate = context.coordinator
        canvas.addGestureRecognizer(hover)
        apply(to: canvas)
        return canvas
    }

    func updateUIView(_ canvas: PKCanvasView, context: Context) {
        context.coordinator.parent = self
        // Saved ink can arrive after the page is on screen; show it rather than drawing over it.
        if canvas.drawing != drawing { canvas.drawing = drawing }
        context.coordinator.hold?.isEnabled = !fingerDraws && onFingerHold != nil
        apply(to: canvas)
    }

    private func apply(to canvas: PKCanvasView) {
        canvas.tool = Self.pencilKitTool(for: tool, pen: pen)
        canvas.drawingPolicy = fingerDraws ? .anyInput : .pencilOnly
    }

    static func pencilKitTool(for tool: InkTool, pen: PenColor = .red) -> PKTool {
        switch tool {
        case .pen: return PKInkingTool(.pen, color: pen.uiColor, width: 2)
        case .highlighter: return PKInkingTool(.marker, color: .systemYellow, width: 10)
        case .eraser: return PKEraserTool(.vector)
        case .xray: return PKInkingTool(.marker, color: .systemBlue, width: 6)
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class Coordinator: NSObject, PKCanvasViewDelegate, UIGestureRecognizerDelegate {
        var parent: InkCanvas
        weak var hold: UILongPressGestureRecognizer?
        init(parent: InkCanvas) { self.parent = parent }

        @objc func held(_ gesture: UILongPressGestureRecognizer) {
            guard gesture.state == .began, let view = gesture.view else { return }
            parent.onFingerHold?(gesture.location(in: view))
        }

        @objc func erasing(_ gesture: UIGestureRecognizer) {
            guard parent.tool == .eraser, let view = gesture.view else { return }
            switch gesture.state {
            case .began, .changed, .ended: parent.onErase?(gesture.location(in: view))
            default: break
            }
        }

        @objc func hovered(_ gesture: UIHoverGestureRecognizer) {
            guard let view = gesture.view else { return }
            switch gesture.state {
            case .began, .changed:
                parent.onHover?(HoverPreview.shows(zOffset: gesture.zOffset, prefersPreview: HoverPreview.systemPrefersPreview)
                                ? gesture.location(in: view) : nil)
            default:
                parent.onHover?(nil)
            }
        }

        func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }

        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            if parent.tool == .xray || parent.tool == .highlighter,
               canvasView.drawing.strokes.count > parent.drawing.strokes.count,
               let stroke = canvasView.drawing.strokes.last {
                // An X-ray circle or a highlighter swipe is a gesture, not ink: lift it off the page and leave the
                // saved ink as it was.
                let bounds = stroke.renderBounds
                let kept = parent.drawing
                DispatchQueue.main.async { canvasView.drawing = kept }
                if parent.tool == .xray { parent.onCircle?(bounds) } else { parent.onSwipe?(bounds) }
                return
            }
            parent.drawing = canvasView.drawing
        }
    }
}

extension PenColor {
    /// Ink colours. PencilKit lightens dark ink on a dark page by itself, so black stays readable in dark mode.
    var uiColor: UIColor {
        switch self {
        case .black: .black
        case .red: .systemRed
        case .blue: .systemBlue
        }
    }
}
