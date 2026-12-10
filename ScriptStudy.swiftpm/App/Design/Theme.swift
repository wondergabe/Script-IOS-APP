import SwiftUI
import UIKit

/// Scripty's look: paper on a quiet desk, dark ink, and one red pencil for everything the writer can act on
/// (the accent colour in the asset catalog). The rest is system materials, so light and dark mode both hold.
enum Theme {
    /// The desk the pages lie on: a warm grey by day, near black by night.
    static let desk = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.075, green: 0.078, blue: 0.094, alpha: 1)
        : UIColor(red: 0.925, green: 0.918, blue: 0.902, alpha: 1) })

    /// Script paper: a touch warmer than white by day, a lifted grey by night so the page still reads as a sheet.
    static let paper = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.125, green: 0.129, blue: 0.145, alpha: 1)
        : UIColor(red: 1.0, green: 0.996, blue: 0.984, alpha: 1) })

    /// The brass of a screenplay's brads, used on the library's title-page cards.
    static let brass = LinearGradient(colors: [Color(red: 0.95, green: 0.82, blue: 0.48), Color(red: 0.72, green: 0.53, blue: 0.18)],
                                      startPoint: .topLeading, endPoint: .bottomTrailing)

    /// Glyphs on an accent fill: white on the deep red by day, near black on the lighter red by night (both over 5:1).
    static let onAccent = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0.08, alpha: 1) : .white })

    static let pageShadow = Color.black.opacity(0.14)
    static let cardRadius: CGFloat = 14
    static let font = "Courier"
}

extension View {
    /// The floating glass panels (tool rail, page indicator, palette).
    func floatingPanel<S: InsettableShape>(_ shape: S) -> some View {
        self
            .background(.regularMaterial, in: shape)
            .overlay(shape.strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
    }
}
