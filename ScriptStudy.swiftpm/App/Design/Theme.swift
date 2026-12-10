import CoreText
import SwiftUI
import UIKit

/// Scripty's look: paper on a quiet desk, dark ink, and one red pencil for everything the writer can act on
/// (the accent colour in the asset catalog). The rest is system materials, so light and dark mode both hold.
enum Theme {
    /// The editor's red pencil, from the asset catalog. Named rather than read from the environment, so every
    /// container (sheets, the inspector) shows the same colour.
    static let accent = Color("AccentColor")

    /// The desk the pages lie on: a warm grey by day, near black by night.
    static let desk = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.075, green: 0.078, blue: 0.094, alpha: 1)
        : UIColor(red: 0.925, green: 0.918, blue: 0.902, alpha: 1) })

    /// Script paper: a touch warmer than white by day, a lifted grey by night so the page still reads as a sheet.
    static let paper = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.125, green: 0.129, blue: 0.145, alpha: 1)
        : UIColor(red: 1.0, green: 0.996, blue: 0.984, alpha: 1) })

    /// Glyphs on an accent fill: white on the deep red by day, near black on the lighter red by night (both over 5:1).
    static let onAccent = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(white: 0.08, alpha: 1) : .white })

    static let pageShadow = Color.black.opacity(0.14)
    static let cardRadius: CGFloat = 14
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

/// The script typeface. Courier Prime (SIL Open Font License, bundled as data assets with its licence) is the
/// screenwriter's Courier, drawn for print; it has Courier's 7.2 pt character width at 12 pt, so pages, cues and the
/// ink and highlights laid over them land exactly where they did. If it can't be loaded, system Courier is used.
enum ScriptFont {
    static let regular = "CourierPrime-Regular"
    static let bold = "CourierPrime-Bold"

    /// Registers the bundled faces once, at launch. Safe to call again.
    static func register() {
        for name in [regular, bold] where UIFont(name: name, size: 12) == nil {
            guard let data = NSDataAsset(name: name)?.data,
                  let provider = CGDataProvider(data: data as CFData),
                  let font = CGFont(provider) else { continue }
            CTFontManagerRegisterGraphicsFont(font, nil)
        }
    }

    static func font(size: CGFloat, bold isBold: Bool = false) -> Font {
        let name = isBold ? bold : regular
        if UIFont(name: name, size: size) != nil { return .custom(name, fixedSize: size) }
        return .custom("Courier", fixedSize: size).weight(isBold ? .bold : .regular)
    }
}
