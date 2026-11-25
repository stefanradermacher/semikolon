// Copyright 2026 Stefan Radermacher
//
// NOT covered by the Apache License 2.0 that applies to the rest of Semikolon.
// This file draws the app icon and the document icon, which are marks of
// Stefan Radermacher and are reserved. See TRADEMARKS.md.

import AppKit

// Draws the Semikolon app icon into the asset catalog and the document icon into Resources.
// Usage (from the project folder): swift scripts/make_icon.swift
// All drawing is done on a 1024 × 1024 canvas and scaled for the smaller sizes.

// MARK: helpers
func c(_ hex: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255, blue: CGFloat(hex & 0xff) / 255, alpha: a)
}
func rr(_ r: NSRect, _ radius: CGFloat) -> NSBezierPath { NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius) }
var ctx: CGContext { NSGraphicsContext.current!.cgContext }
/// Output size relative to 1024; shadows are not affected by the scaled drawing, so they scale by hand.
var outputScale: CGFloat = 1
func shadow(_ blur: CGFloat, _ dy: CGFloat, _ alpha: CGFloat) {
    ctx.setShadow(offset: CGSize(width: 0, height: dy * outputScale), blur: blur * outputScale,
                  color: NSColor.black.withAlphaComponent(alpha).cgColor)
}
func noShadow() { ctx.setShadow(offset: .zero, blur: 0, color: nil) }

// MARK: colours

let greenTop = c(0x3FAE86), greenBottom = c(0x16694F)     // spring green background
let gridInk = c(0x2B2F3A, 0.55)                           // lines and text bars on the document icon
let headerFill = c(0xD3EBE1)                              // header row of the document icon
let accent = c(0xE8702E)                                  // the semicolon on the document icon

// MARK: parts

/// Squircle background on the macOS icon grid, with the faint grid of a table.
func background() {
    let path = rr(NSRect(x: 100, y: 100, width: 824, height: 824), 185)
    NSGradient(starting: greenTop, ending: greenBottom)!.draw(in: path, angle: -90)
    ctx.saveGState(); path.addClip()
    NSGradient(starting: NSColor.white.withAlphaComponent(0.16), ending: NSColor.white.withAlphaComponent(0))!
        .draw(in: NSRect(x: 100, y: 600, width: 824, height: 324), angle: -90)
    NSColor.white.withAlphaComponent(0.13).setFill()
    for i in 1..<5 {
        let p = 100 + CGFloat(i) * 824 / 5
        NSBezierPath(rect: NSRect(x: p - 5, y: 100, width: 10, height: 824)).fill()
        NSBezierPath(rect: NSRect(x: 100, y: p - 5, width: 824, height: 10)).fill()
    }
    ctx.restoreGState()
}

/// A semicolon: a dot above a dot with the tail of a comma. `x` is the centre line, `y` the
/// centre of the lower dot, `r` the radius of the dots.
func semicolonParts(x: CGFloat, y: CGFloat, r: CGFloat) -> [NSBezierPath] {
    let upper = NSBezierPath(ovalIn: NSRect(x: x - r, y: y + r * 3.05 - r, width: r * 2, height: r * 2))
    let lower = NSBezierPath(ovalIn: NSRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    let tail = NSBezierPath()
    tail.move(to: NSPoint(x: x + r, y: y))
    tail.curve(to: NSPoint(x: x - r * 0.95, y: y - r * 2.7),
               controlPoint1: NSPoint(x: x + r * 1.0, y: y - r * 1.5), controlPoint2: NSPoint(x: x + r * 0.2, y: y - r * 2.3))
    tail.curve(to: NSPoint(x: x - r * 0.45, y: y - r * 0.2),
               controlPoint1: NSPoint(x: x - r * 0.1, y: y - r * 1.9), controlPoint2: NSPoint(x: x - r * 0.35, y: y - r * 1.1))
    tail.close()
    return [upper, lower, tail]
}

func drawSemicolon(x: CGFloat, y: CGFloat, r: CGFloat, fill: NSColor, outline: NSColor? = nil, outlineWidth: CGFloat = 0) {
    let parts = semicolonParts(x: x, y: y, r: r)
    // One layer, so that a shadow set by the caller falls once around the whole sign.
    ctx.beginTransparencyLayer(auxiliaryInfo: nil)
    defer { ctx.endTransparencyLayer() }
    if let outline {
        outline.setStroke()
        for part in parts { part.lineWidth = outlineWidth * 2; part.lineJoinStyle = .round; part.stroke() }
    }
    fill.setFill()
    for part in parts { part.fill() }
}

// MARK: icons

/// The app icon: a big white semicolon on a spring green square with the grid of a table behind it.
func drawIcon() {
    background()
    shadow(30, -16, 0.35)
    drawSemicolon(x: 512, y: 440, r: 92, fill: .white)
    noShadow()
}

/// The document icon: a page with a folded green corner, a table on it with a header row, and the
/// orange semicolon on its corner.
func drawDocumentIcon() {
    let r = NSRect(x: 142, y: 40, width: 740, height: 950)
    let fold = r.width * 0.27
    let page = NSBezierPath()
    page.move(to: NSPoint(x: r.minX, y: r.minY)); page.line(to: NSPoint(x: r.maxX, y: r.minY))
    page.line(to: NSPoint(x: r.maxX, y: r.maxY - fold)); page.line(to: NSPoint(x: r.maxX - fold, y: r.maxY))
    page.line(to: NSPoint(x: r.minX, y: r.maxY)); page.close()
    shadow(34, -14, 0.34); NSColor.white.setFill(); page.fill(); noShadow()

    let margin = r.width * 0.1
    let columns = 3, rows = 8
    let table = NSRect(x: r.minX + margin, y: r.minY + margin, width: r.width - 2 * margin, height: r.height - fold - margin * 1.6)
    let cellW = table.width / CGFloat(columns), cellH = table.height / CGFloat(rows)

    headerFill.setFill()
    NSBezierPath(rect: NSRect(x: table.minX, y: table.maxY - cellH, width: table.width, height: cellH)).fill()
    gridInk.setFill()
    for i in 0...columns { NSBezierPath(rect: NSRect(x: table.minX + CGFloat(i) * cellW - 4, y: table.minY, width: 8, height: table.height)).fill() }
    for j in 0...rows { NSBezierPath(rect: NSRect(x: table.minX, y: table.minY + CGFloat(j) * cellH - 4, width: table.width, height: 8)).fill() }

    // Text bars in the cells; the last cell holds the semicolon.
    let widths: [CGFloat] = [0.55, 0.7, 0.4, 0.8, 0.5, 0.65, 0.6, 0.45, 0.75]
    var n = 0
    for row in 0..<rows {
        for col in 0..<columns {
            let w = (cellW - 44) * widths[n % widths.count]; n += 1
            let x = table.minX + CGFloat(col) * cellW + 22
            let y = table.maxY - CGFloat(row + 1) * cellH + cellH / 2 - 11
            (row == 0 ? c(0x16694F, 0.8) : c(0x2B2F3A, 0.45)).setFill()
            rr(NSRect(x: x, y: y, width: w, height: 22), 11).fill()
        }
    }
    // The orange semicolon sits on the lower right corner of the table, with a white edge.
    shadow(16, -8, 0.3)
    drawSemicolon(x: table.maxX - 30, y: table.minY + 150, r: 36, fill: accent, outline: .white, outlineWidth: 12)
    noShadow()

    let corner = NSBezierPath()
    corner.move(to: NSPoint(x: r.maxX - fold, y: r.maxY)); corner.line(to: NSPoint(x: r.maxX - fold, y: r.maxY - fold))
    corner.line(to: NSPoint(x: r.maxX, y: r.maxY - fold)); corner.close()
    shadow(12, -5, 0.22); greenBottom.setFill(); corner.fill(); noShadow()
}

// MARK: output

let out = URL(fileURLWithPath: "Resources/Assets.xcassets/AppIcon.appiconset")
try? FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

func png(_ px: Int, _ draw: () -> Void = drawIcon) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    outputScale = CGFloat(px) / 1024
    ctx.scaleBy(x: outputScale, y: outputScale)
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

var images: [String] = []
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(size)x\(size)\(scale == 2 ? "@2x" : "").png"
        try! png(size * scale).write(to: out.appendingPathComponent(name))
        images.append("""
            { "filename" : "\(name)", "idiom" : "mac", "scale" : "\(scale)x", "size" : "\(size)x\(size)" }
        """)
    }
}

// Document icon as .icns next to the app icon
let docSet = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("DocumentIcon.iconset")
try? FileManager.default.removeItem(at: docSet)
try! FileManager.default.createDirectory(at: docSet, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    try! png(size, drawDocumentIcon).write(to: docSet.appendingPathComponent("icon_\(size)x\(size).png"))
    try! png(size * 2, drawDocumentIcon).write(to: docSet.appendingPathComponent("icon_\(size)x\(size)@2x.png"))
}
let iconutil = Process()
iconutil.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
iconutil.arguments = ["-c", "icns", docSet.path, "-o", "Resources/DocumentIcon.icns"]
try! iconutil.run()
iconutil.waitUntilExit()
try? FileManager.default.removeItem(at: docSet)

let contents = """
{
  "images" : [
\(images.joined(separator: ",\n"))
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}

"""
try! contents.write(to: out.appendingPathComponent("Contents.json"), atomically: true, encoding: .utf8)
