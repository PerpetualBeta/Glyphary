#!/usr/bin/env swift
import AppKit
import CoreText

// Draws the Glyphary icon: the Baskerville ampersand on the Jorvik brand
// plate. Usage:
// swift generate_icon.swift Resources/Glyphary.iconset
// CG coordinate origin: bottom-left.
//
// Swift's Core Text overlay exposes no per-glyph ink metrics, so the glyph is
// fitted and centred by measurement: a scratch render is pixel-scanned for
// the near-white ink, and the size and centre shift derived from that scan
// are applied to the final draw. The probes render onto a double-size canvas
// with the plate in its corner, because the ampersand's ink sits well to one
// side of the pen and would otherwise clip at the plate edge and corrupt the
// scan. The final render is scanned again and the residual reported.

let brandTop    = CGColor(srgbRed: 0.05, green: 0.32, blue: 0.58, alpha: 1)   // #0D5294
let brandBottom = CGColor(srgbRed: 0.00, green: 0.20, blue: 0.42, alpha: 1)   // #00356B
let ink         = NSColor(srgbRed: 0.97, green: 0.98, blue: 1.00, alpha: 1)   // near-white, faint blue

let ampersand = "&"
let probePlate = 1024                       // the plate size the ink is measured at
let inkTarget: CGFloat = 0.64               // the ink's share of the plate, limiting axis
let probeFont = NSFont(name: "Baskerville", size: 1000)
    ?? NSFont(name: "Baskerville-Italic", size: 1000)
    ?? NSFont.systemFont(ofSize: 1000)

// MARK: - Drawing

/// The plate at the origin of a `canvas`-square context, the ampersand drawn
/// relative to the plate centre.
func drawIcon(ctx: CGContext, plate: CGFloat, canvas: CGFloat, fontSize: CGFloat, penShift: CGPoint) {
    // 1. Brand plate: full bleed, radius 0.22, vertical gradient.
    let cs = CGColorSpace(name: CGColorSpace.sRGB)!
    let path = CGPath(roundedRect: CGRect(x: 0, y: 0, width: plate, height: plate),
                      cornerWidth: plate * 0.22, cornerHeight: plate * 0.22, transform: nil)
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    let grad = CGGradient(colorsSpace: cs, colors: [brandTop, brandBottom] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(grad, start: CGPoint(x: plate / 2, y: plate), end: CGPoint(x: plate / 2, y: 0), options: [])
    ctx.restoreGState()

    // 2. The ampersand, centred on the plate.
    let str = NSAttributedString(string: ampersand,
                                 attributes: [.font: probeFont.withSize(fontSize), .foregroundColor: ink])
    let line = CTLineCreateWithAttributedString(str)
    var ascent: CGFloat = 0, descent: CGFloat = 0, width: CGFloat = 0
    CTLineGetTypographicBounds(line, &ascent, &descent, &width)
    // The pen sits at the plate centre (the line's typographic width reads as
    // zero, so there is no advance to centre); the measured ink shift does
    // the actual centreing.
    let pen = CGPoint(x: plate / 2 + penShift.x, y: plate / 2 - (ascent - descent) / 2 + penShift.y)

    ctx.saveGState()
    ctx.setShadow(offset: CGSize(width: 0, height: -plate * 0.008), blur: plate * 0.02,
                  color: CGColor(gray: 0, alpha: 0.30))
    ctx.textPosition = pen
    CTLineDraw(line, ctx)
    ctx.restoreGState()
}

func renderIcon(plate: Int, canvas: Int, fontSize: CGFloat, penShift: CGPoint) -> NSBitmapImageRep? {
    guard let bmp = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: canvas, pixelsHigh: canvas,
                                     bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                     colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
          let ctx = NSGraphicsContext(bitmapImageRep: bmp)?.cgContext else { return nil }
    drawIcon(ctx: ctx, plate: CGFloat(plate), canvas: CGFloat(canvas), fontSize: fontSize, penShift: penShift)
    return bmp
}

/// The ampersand's ink box in image coordinates (top-left origin): the only
/// near-white pixels on the blue plate are the glyph.
func inkBox(of rep: NSBitmapImageRep) -> CGRect {
    let w = rep.pixelsWide, h = rep.pixelsHigh
    guard let data = rep.bitmapData else { return .zero }
    var minX = w, minY = h, maxX = -1, maxY = -1
    for y in 0..<h {
        for x in 0..<w {
            let i = (y * w + x) * 4
            if data[i] > 220 && data[i + 1] > 220 && data[i + 2] > 230 {
                if x < minX { minX = x }
                if x > maxX { maxX = x }
                if y < minY { minY = y }
                if y > maxY { maxY = y }
            }
        }
    }
    guard maxX >= 0 else { return .zero }
    return CGRect(x: minX, y: minY, width: maxX - minX + 1, height: maxY - minY + 1)
}

// MARK: - Measure, then draw

// Pass 1: a scratch render; the scan gives the ink's geometry at that size.
// The double-size canvas keeps the ink away from every edge.
let scratchFont: CGFloat = 500
guard let scratch = renderIcon(plate: probePlate, canvas: probePlate * 2,
                               fontSize: scratchFont, penShift: .zero) else {
    fatalError("scratch render failed")
}
let scratchInk = inkBox(of: scratch)
guard scratchInk.width > 0 else { fatalError("no ink found in the scratch render") }

// Pass 2: the final size for the probe plate, from the measured ink, and the
// shift that centres the ink. The ink geometry scales linearly with the font
// size, so the same relative numbers hold at every output size.
let finalFontProbe = scratchFont
    * min(inkTarget * CGFloat(probePlate) / scratchInk.width,
          inkTarget * CGFloat(probePlate) / scratchInk.height)
guard let probe = renderIcon(plate: probePlate, canvas: probePlate * 2,
                             fontSize: finalFontProbe, penShift: .zero) else {
    fatalError("probe render failed")
}
let probeInk = inkBox(of: probe)
let center = CGFloat(probePlate) / 2
// The plate sits at the origin of the double-size canvas, so the image y is
// measured from the top of the canvas: the ink centre in CG coordinates is
// (cx, canvas - cy). The pen moves by the gap to the plate centre.
let canvas = CGFloat(probePlate) * 2
let penShift = CGPoint(x: center - probeInk.midX.rounded(),
                       y: center - (canvas - probeInk.midY).rounded())

guard let check = renderIcon(plate: probePlate, canvas: probePlate * 2,
                             fontSize: finalFontProbe, penShift: penShift) else {
    fatalError("final render failed")
}
let checkInk = inkBox(of: check)
let residual = CGPoint(x: abs(checkInk.midX - center),
                       y: abs((canvas - checkInk.midY) - center))
print("Ink at probe: \(Int(checkInk.width))x\(Int(checkInk.height)) px of \(probePlate), " +
      "centre offset after shift \(residual.x) x \(residual.y) px")

// MARK: - Output

let destDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : FileManager.default.currentDirectoryPath
try? FileManager.default.createDirectory(atPath: destDir, withIntermediateDirectories: true)
let sizes: [(String, Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32), ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256), ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512), ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
]
for (filename, pixels) in sizes {
    let scale = CGFloat(pixels) / CGFloat(probePlate)
    let font = finalFontProbe * scale
    let shift = CGPoint(x: penShift.x * scale, y: penShift.y * scale)
    guard let bmp = renderIcon(plate: pixels, canvas: pixels, fontSize: font, penShift: shift),
          let data = bmp.representation(using: .png, properties: [:]) else {
        print("✗  Failed: \(filename)")
        continue
    }
    try! data.write(to: URL(fileURLWithPath: destDir).appendingPathComponent(filename))
    print("✓  \(filename)  (\(pixels)px)")
}
