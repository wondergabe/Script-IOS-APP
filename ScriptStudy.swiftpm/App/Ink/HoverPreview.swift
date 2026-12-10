import Observation
import SwiftUI
import UIKit

/// The mark a hovering Pencil is about to make: the pen's colour and size, the highlighter's band, the eraser's
/// ring, or the X-ray's dashed ring. It follows the Pencil tip and vanishes as it touches down or lifts away.
struct HoverPreview: View {
    let tool: InkTool
    let pen: PenColor

    var body: some View {
        switch tool {
        case .pen:
            Circle().fill(Color(pen.uiColor)).frame(width: 5, height: 5)
                .overlay(Circle().strokeBorder(Color.primary.opacity(0.25), lineWidth: 0.5).padding(-2))
        case .highlighter:
            RoundedRectangle(cornerRadius: 2).fill(Color.yellow.opacity(0.55)).frame(width: 5, height: 12)
        case .eraser:
            Circle().strokeBorder(Color.primary.opacity(0.6), lineWidth: 1).frame(width: 16, height: 16)
        case .xray:
            Circle().strokeBorder(Color.blue, style: StrokeStyle(lineWidth: 1.5, dash: [3, 2])).frame(width: 16, height: 16)
        }
    }

    /// Only the Pencil hovers above the glass (a pointer's zOffset is 0), and only if the writer wants previews.
    static func shows(zOffset: CGFloat, prefersPreview: Bool) -> Bool {
        zOffset > 0 && prefersPreview
    }

    /// Settings › Apple Pencil › Show Hover Tool Preview, where the system reports it (iPadOS 17.5 and later).
    static var systemPrefersPreview: Bool {
        if #available(iOS 17.5, *) { return UIPencilInteraction.prefersHoverToolPreview }
        return true
    }
}

/// Where the Pencil is hovering. Observed only by `HoverLayer`.
@Observable final class HoverTracker {
    var point: CGPoint?
}

struct HoverLayer: View {
    let tracker: HoverTracker
    let tool: InkTool
    let pen: PenColor

    var body: some View {
        if let point = tracker.point {
            HoverPreview(tool: tool, pen: pen)
                .position(point)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
