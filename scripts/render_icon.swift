// Draws the SwiftDNS Bench app icon (the Leaderboard design) as a 1024 px PNG.
// Usage: swift scripts/render_icon.swift <output.png>
import AppKit

let size = 1024
let ctx = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
    space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!
// Draw in top-left coordinates, like the SVG mock.
ctx.translateBy(x: 0, y: CGFloat(size))
ctx.scaleBy(x: 1, y: -1)

func color(_ hex: UInt32) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
}

// Tile: the macOS rounded square with a soft shadow and a top-to-bottom blue gradient.
let tile = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824),
                  cornerWidth: 185, cornerHeight: 185, transform: nil)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: CGColor(gray: 0, alpha: 0.3))
ctx.addPath(tile)
ctx.setFillColor(color(0x0B3D91))
ctx.fillPath()
ctx.restoreGState()
ctx.saveGState()
ctx.addPath(tile)
ctx.clip()
let gradient = CGGradient(colorsSpace: nil, colors: [color(0x1450B8), color(0x0B3D91)] as CFArray, locations: [0, 1])!
ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: 100), end: CGPoint(x: 0, y: 924), options: [])
ctx.restoreGState()

// Leaderboard bars: fastest (green, shortest) on top, then sage and lavender.
for (y, width, hex) in [(260, 380, 0x30D158), (460, 520, 0xA6D1B4), (660, 660, 0xC6B4E3)] as [(CGFloat, CGFloat, UInt32)] {
    ctx.addPath(CGPath(roundedRect: CGRect(x: 200, y: y, width: width, height: 110),
                       cornerWidth: 55, cornerHeight: 55, transform: nil))
    ctx.setFillColor(color(hex))
    ctx.fillPath()
}

// White lightning bolt after the green bar.
let bolt: [CGPoint] = [(60, 0), (0, 80), (42, 80), (28, 140), (100, 52), (56, 52), (80, 0)]
    .map { CGPoint(x: 620 + $0.0 * 1.2, y: 255 + $0.1 * 1.2) }
ctx.addLines(between: bolt)
ctx.closePath()
ctx.setFillColor(.white)
ctx.fillPath()

let out = URL(fileURLWithPath: CommandLine.arguments[1])
let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
try rep.representation(using: .png, properties: [:])!.write(to: out)
