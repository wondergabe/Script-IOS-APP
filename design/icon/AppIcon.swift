import AppKit
import CoreGraphics

// Draws App/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png. On a Mac: swift design/icon/AppIcon.swift <out.png>
// Scripty app icon: a screenplay page held by two brass brads, with a red pencil circle around the dialogue.
let size: CGFloat = 1024
let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.png"
let cs = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(data: nil, width: Int(size), height: Int(size), bitsPerComponent: 8, bytesPerRow: 0,
                    space: cs, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!

func rgb(_ hex: UInt32, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: a)
}

// Flip so y runs down, like a page.
ctx.translateBy(x: 0, y: size); ctx.scaleBy(x: 1, y: -1)

// Background: deep ink, lighter at the top like light falling on a desk.
let bg = CGGradient(colorsSpace: cs, colors: [rgb(0x2B3A6B), rgb(0x151C38)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(bg, start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: size), options: [])
let glow = CGGradient(colorsSpace: cs, colors: [rgb(0x5B6FB8, 0.35), rgb(0x5B6FB8, 0)] as CFArray, locations: [0, 1])!
ctx.drawRadialGradient(glow, startCenter: CGPoint(x: 380, y: 260), startRadius: 0, endCenter: CGPoint(x: 380, y: 260), endRadius: 620, options: [])

// The page, tilted a little, with a soft shadow.
ctx.saveGState()
ctx.translateBy(x: 512, y: 520)
ctx.rotate(by: -5 * .pi / 180)
ctx.scaleBy(x: 1.1, y: 1.1)
let page = CGRect(x: -250, y: -330, width: 500, height: 660)
ctx.setShadow(offset: CGSize(width: 0, height: 28), blur: 60, color: rgb(0x000000, 0.45))
ctx.addPath(CGPath(roundedRect: page, cornerWidth: 26, cornerHeight: 26, transform: nil))
ctx.setFillColor(rgb(0xFBF7EE)); ctx.fillPath()
ctx.setShadow(offset: .zero, blur: 0, color: nil)

// Brass brads down the binding edge.
for y in [-230.0, 230.0] {
    let c = CGPoint(x: -205, y: y)
    let brass = CGGradient(colorsSpace: cs, colors: [rgb(0xF3D27A), rgb(0xB8862E)] as CFArray, locations: [0, 1])!
    ctx.saveGState()
    ctx.addEllipse(in: CGRect(x: c.x - 17, y: c.y - 17, width: 34, height: 34)); ctx.clip()
    ctx.drawRadialGradient(brass, startCenter: CGPoint(x: c.x - 6, y: c.y - 6), startRadius: 0, endCenter: c, endRadius: 20, options: [.drawsAfterEndLocation])
    ctx.restoreGState()
}

// Screenplay layout: a scene heading, action, then a centred cue and dialogue.
func bar(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: CGColor) {
    ctx.addPath(CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: h / 2, cornerHeight: h / 2, transform: nil))
    ctx.setFillColor(c); ctx.fillPath()
}
let ink = rgb(0x1E2233), grey = rgb(0x1E2233, 0.28)
bar(-150, -240, 250, 26, ink)              // INT. HEADING
bar(-150, -186, 350, 16, grey)             // action
bar(-150, -156, 330, 16, grey)
bar(-150, -126, 220, 16, grey)
bar(-40, -50, 120, 22, ink)                // CUE
bar(-95, -8, 230, 16, grey)                // dialogue
bar(-95, 22, 210, 16, grey)
bar(-95, 52, 170, 16, grey)
bar(-150, 128, 350, 16, grey)              // action
bar(-150, 158, 290, 16, grey)
bar(-150, 188, 320, 16, grey)

// A red pencil loop around the dialogue: one hand-drawn stroke that overshoots where it closes.
let loop = CGMutablePath()
loop.move(to: CGPoint(x: 150, y: -70))
loop.addCurve(to: CGPoint(x: 205, y: 8), control1: CGPoint(x: 188, y: -52), control2: CGPoint(x: 210, y: -26))
loop.addCurve(to: CGPoint(x: 10, y: 112), control1: CGPoint(x: 198, y: 80), control2: CGPoint(x: 112, y: 116))
loop.addCurve(to: CGPoint(x: -168, y: 14), control1: CGPoint(x: -96, y: 108), control2: CGPoint(x: -170, y: 74))
loop.addCurve(to: CGPoint(x: 20, y: -104), control1: CGPoint(x: -166, y: -54), control2: CGPoint(x: -84, y: -106))
loop.addCurve(to: CGPoint(x: 196, y: -96), control1: CGPoint(x: 96, y: -103), control2: CGPoint(x: 160, y: -108))
ctx.addPath(loop)
ctx.setStrokeColor(rgb(0xE0412F)); ctx.setLineWidth(17); ctx.setLineCap(.round); ctx.setLineJoin(.round)
ctx.strokePath()
ctx.restoreGState()

let image = ctx.makeImage()!
let rep = NSBitmapImageRep(cgImage: image)
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
print(out)
