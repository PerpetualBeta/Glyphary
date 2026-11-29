#!/usr/bin/env swift
import AppKit

// Draws the Glyphary icon: a grid of four glyph tiles on the Jorvik brand
// plate, the top-left tile holding a star for the favorites. Usage:
// swift generate_icon.swift Resources/Glyphary.iconset
// CG coordinate origin: bottom-left.

let brandTop    = CGColor(srgbRed: 0.05, green: 0.32, blue: 0.58, alpha: 1)   // #0D5294
let brandBottom = CGColor(srgbRed: 0.00, green: 0.20, blue: 0.42, alpha: 1)   // #00356B
let tile        = CGColor(srgbRed: 0.97, green: 0.98, blue: 1.00, alpha: 1)
let tileDim     = CGColor(srgbRed: 0.80, green: 0.84, blue: 0.90, alpha: 1)   // cool, slightly blue
let starInk     = CGColor(srgbRed: 0.05, green: 0.32, blue: 0.58, alpha: 1)   // the star, brand blue

func drawIcon(ctx: CGContext, s: CGFloat) {
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!

    // 1. Brand plate: full bleed, radius 0.22, vertical gradient.
    let plate = CGPath(roundedRect: CGRect(x: 0, y: 0, width: s, height: s),
                       cornerWidth: s * 0.22, cornerHeight: s * 0.22, transform: nil)
    ctx.saveGState()
    ctx.addPath(plate)
    ctx.clip()
    let grad = CGGradient(colorsSpace: cs, colors: [brandTop, brandBottom] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: s / 2, y: s), end: CGPoint(x: s / 2, y: 0), options: [])
    ctx.restoreGState()

    // 2. The grid: 2x2 tiles, centred, with air around them.
    let tileSize = s * 0.27
    let gap = s * 0.055
    let grid = 2 * tileSize + gap
    let origin = (s - grid) / 2
    let positions: [CGPoint] = [
        CGPoint(x: origin, y: origin + tileSize + gap),                 // top-left
        CGPoint(x: origin + tileSize + gap, y: origin + tileSize + gap), // top-right
        CGPoint(x: origin, y: origin),                                  // bottom-left
        CGPoint(x: origin + tileSize + gap, y: origin),                 // bottom-right
    ]
    for (i, p) in positions.enumerated() {
        let rect = CGRect(x: p.x, y: p.y, width: tileSize, height: tileSize)
        let path = CGPath(roundedRect: rect, cornerWidth: tileSize * 0.18,
                          cornerHeight: tileSize * 0.18, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -s * 0.008), blur: s * 0.02,
                      color: CGColor(gray: 0, alpha: 0.30))
        ctx.addPath(path)
        ctx.setFillColor(i == 0 ? tile : tileDim)
        ctx.fillPath()
        ctx.restoreGState()
    }

    // 3. The star, punched in the top-left tile.
    let center = CGPoint(x: positions[0].x + tileSize / 2, y: positions[0].y + tileSize / 2)
    ctx.addPath(starPath(center: center, outer: tileSize * 0.30, inner: tileSize * 0.125))
    ctx.setFillColor(starInk)
    ctx.fillPath()
}

/// A five-point star, point up.
func starPath(center: CGPoint, outer: CGFloat, inner: CGFloat) -> CGPath {
    let p = CGMutablePath()
    for i in 0..<10 {
        let r = i.isMultiple(of: 2) ? outer : inner
        let a = CGFloat.pi / 2 + CGFloat(i) * .pi / 5
        let pt = CGPoint(x: center.x + r * cos(a), y: center.y + r * sin(a))
        if i == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
    }
    p.closeSubpath()
    return p
}

func renderIcon(pixels: Int) -> Data? {
    guard let bmp = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                                     bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                     colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
          let ctx = NSGraphicsContext(bitmapImageRep: bmp)?.cgContext else { return nil }
    drawIcon(ctx: ctx, s: CGFloat(pixels))
    return bmp.representation(using: .png, properties: [:])
}

let destDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : FileManager.default.currentDirectoryPath
try? FileManager.default.createDirectory(atPath: destDir, withIntermediateDirectories: true)
let sizes: [(String, Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32), ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256), ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512), ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
]
for (filename, pixels) in sizes {
    if let data = renderIcon(pixels: pixels) {
        try! data.write(to: URL(fileURLWithPath: destDir).appendingPathComponent(filename))
        print("✓  \(filename)  (\(pixels)px)")
    } else {
        print("✗  Failed: \(filename)")
    }
}
