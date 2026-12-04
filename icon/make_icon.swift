// Usage: swift make_icon.swift [output folder] [glyph height ratio]
//
// Draws two icons that sit well next to the built-in Finder toolbar buttons:
//   light.icns  black (85%) glyph, for Light Mode
//   dark.icns   white (85%) glyph, for Dark Mode
// Finder ignores the Dark Mode images inside a custom icon, so build.sh installs two copies of the
// app, one with each icon, and watch_appearance.swift swaps them when the appearance changes.
//   - Shape: the SF Symbol "square.and.pencil", glyph only, no background.
//     It is drawn from the symbols installed on this Mac; no Apple artwork is stored in the repository.
//   - Sharpness: every size (16-1024 px) is drawn separately, with the glyph snapped to the pixel grid.
import AppKit

let outDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
// Height of the glyph's ink relative to the canvas. 0.48 makes it the same size as the
// neighbouring toolbar glyphs (measured on macOS 26/27).
let ratio = CommandLine.arguments.count > 2 ? CGFloat(Double(CommandLine.arguments[2])!) : 0.48
let symbolName = "square.and.pencil"
let weight = NSFont.Weight.medium
let lightInk = NSColor(white: 0, alpha: 0.85)
let darkInk = NSColor(white: 1, alpha: 0.85)

func symbol(pointSize: CGFloat) -> NSImage {
    NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)!
        .withSymbolConfiguration(.init(pointSize: pointSize, weight: weight))!
}

// Bounds of the painted part (ink) of a symbol image; symbol images carry padding.
func inkBounds(_ img: NSImage) -> NSRect {
    let w = Int(img.size.width * 4), h = Int(img.size.height * 4)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    img.draw(in: NSRect(x: 0, y: 0, width: w, height: h))
    NSGraphicsContext.restoreGraphicsState()
    var x0 = w, x1 = 0, y0 = h, y1 = 0
    for y in 0..<h { for x in 0..<w where rep.colorAt(x: x, y: y)!.alphaComponent > 0.1 {
        x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
    // colorAt counts y from the top, NSRect from the bottom.
    return NSRect(x: CGFloat(x0) / 4, y: CGFloat(h - 1 - y1) / 4,
                  width: CGFloat(x1 - x0 + 1) / 4, height: CGFloat(y1 - y0 + 1) / 4)
}

func png(px: Int, ink: NSColor) -> Data {
    let S = CGFloat(px)
    // Pick the point size that makes the ink S * ratio tall.
    let probe = symbol(pointSize: 100)
    let pt = 100 * (S * ratio) / inkBounds(probe).height
    let glyph = symbol(pointSize: pt)
    let ib = inkBounds(glyph)
    // Center the ink and snap it to whole pixels.
    let x = (S - ib.width) / 2 - ib.minX, y = (S - ib.height) / 2 - ib.minY
    let r = NSRect(x: x.rounded(), y: y.rounded(), width: glyph.size.width, height: glyph.size.height)

    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    glyph.draw(in: r)
    ink.set()
    NSRect(x: 0, y: 0, width: S, height: S).fill(using: .sourceAtop)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

func chunk(_ type: String, _ body: Data) -> Data {
    var d = Data(type.utf8)
    var n = UInt32(body.count + 8).bigEndian
    d.append(Data(bytes: &n, count: 4))
    d.append(body)
    return d
}

let types: [(String, Int)] = [
    ("icp4", 16), ("icp5", 32), ("icp6", 64), ("ic07", 128), ("ic08", 256), ("ic09", 512), ("ic10", 1024),
    ("ic11", 32), ("ic12", 64), ("ic13", 256), ("ic14", 512),
]
for (name, ink) in [("light", lightInk), ("dark", darkInk)] {
    var body = Data()
    for (t, px) in types { body += chunk(t, png(px: px, ink: ink)) }
    let url = URL(fileURLWithPath: outDir).appendingPathComponent("\(name).icns")
    try! chunk("icns", body).write(to: url)
    print("Wrote \(url.path)")
}
