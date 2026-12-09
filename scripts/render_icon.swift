// Draws the SwiftDNS Bench app icon (the Leaderboard design).
// Usage: swift scripts/render_icon.swift <output-folder>
//
// Writes:
//   icon-1024.png         classic icon (rounded tile with shadow) for AppIcon.icns, macOS 14 and 15
//   layer-background.png  \
//   layer-bars.png         | full-bleed layers for the macOS 26 Icon Composer icon
//   layer-bolt.png        /
import AppKit

let size = 1024
let folder = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

func color(_ hex: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

/// A 1024 px canvas in the mock's top-left coordinates. Full-bleed layers stretch the mock's
/// 824 px tile (at 100, 100) over the whole canvas, as Icon Composer expects.
func canvas(fullBleed: Bool, _ draw: (CGContext) -> Void) -> CGContext {
    let ctx = CGContext(
        data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    )!
    ctx.translateBy(x: 0, y: CGFloat(size))
    ctx.scaleBy(x: 1, y: -1)
    if fullBleed {
        ctx.scaleBy(x: 1024 / 824, y: 1024 / 824)
        ctx.translateBy(x: -100, y: -100)
    }
    draw(ctx)
    return ctx
}

func save(_ ctx: CGContext, _ name: String) throws {
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
}

let tileRect = CGRect(x: 100, y: 100, width: 824, height: 824)

func drawGradient(_ ctx: CGContext) {
    let gradient = CGGradient(colorsSpace: nil, colors: [color(0x1450B8), color(0x0B3D91)] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 100), end: CGPoint(x: 0, y: 924),
                           options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
}

// Fastest (green, shortest) on top, then sage and lavender.
func drawBars(_ ctx: CGContext) {
    for (y, width, hex) in [(260, 380, 0x30D158), (460, 520, 0xA6D1B4), (660, 660, 0xC6B4E3)] as [(CGFloat, CGFloat, UInt32)] {
        ctx.addPath(CGPath(roundedRect: CGRect(x: 200, y: y, width: width, height: 110),
                           cornerWidth: 55, cornerHeight: 55, transform: nil))
        ctx.setFillColor(color(hex))
        ctx.fillPath()
    }
}

func drawBolt(_ ctx: CGContext) {
    let points: [CGPoint] = [(60, 0), (0, 80), (42, 80), (28, 140), (100, 52), (56, 52), (80, 0)]
        .map { CGPoint(x: 620 + $0.0 * 1.2, y: 255 + $0.1 * 1.2) }
    ctx.addLines(between: points)
    ctx.closePath()
    ctx.setFillColor(.white)
    ctx.fillPath()
}

try save(canvas(fullBleed: false) { ctx in
    // The macOS rounded tile with a soft shadow.
    let tile = CGPath(roundedRect: tileRect, cornerWidth: 185, cornerHeight: 185, transform: nil)
    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: CGColor(gray: 0, alpha: 0.3))
    ctx.addPath(tile)
    ctx.setFillColor(color(0x0B3D91))
    ctx.fillPath()
    ctx.restoreGState()
    ctx.saveGState()
    ctx.addPath(tile)
    ctx.clip()
    drawGradient(ctx)
    ctx.restoreGState()
    drawBars(ctx)
    drawBolt(ctx)
}, "icon-1024.png")
try save(canvas(fullBleed: true, drawGradient), "layer-background.png")
try save(canvas(fullBleed: true, drawBars), "layer-bars.png")
try save(canvas(fullBleed: true, drawBolt), "layer-bolt.png")
