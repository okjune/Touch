// Usage: swift make_icon.swift [output.icns] [glyph height ratio]
//
// Draws an icon that sits well next to the built-in Finder toolbar buttons.
//   - Shape: the SF Symbol "square.and.pencil", glyph only, no background.
//     It is drawn from the symbols installed on this Mac; no Apple artwork is stored in the repository.
//   - Color: black (85%) in Light Mode, white (85%) in Dark Mode, like the toolbar's own glyphs.
//   - Sharpness: every size (16-1024 px) is drawn separately, with the glyph snapped to the pixel grid.
//   - Dark Mode: a dark variant is stored in the same .icns, laid out like the "dynamic icons" of
//     OpenInTerminal-Lite (https://github.com/Ji4n1ng/OpenInTerminal/tree/master/Resources/dynamic-icons):
//     ic09 + info, plus a 0xF229928F chunk that holds the dark ic09 + info.
import AppKit

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.icns"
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

func chunk(_ type: String, _ body: Data) -> Data { chunk(Array(type.utf8), body) }
func chunk(_ type: [UInt8], _ body: Data) -> Data {
    var d = Data(type)
    var n = UInt32(body.count + 8).bigEndian
    d.append(Data(bytes: &n, count: 4))
    d.append(body)
    return d
}

func info(_ name: String) -> Data {
    let dict: NSDictionary = ["name": name, "assetcatalog-reference": NSDictionary()]
    return try! NSKeyedArchiver.archivedData(withRootObject: dict, requiringSecureCoding: false)
}

// Light Mode: one separately drawn image per size.
let lightTypes: [(String, Int)] = [
    ("icp4", 16), ("icp5", 32), ("icp6", 64), ("ic07", 128), ("ic08", 256), ("ic09", 512), ("ic10", 1024),
    ("ic11", 32), ("ic12", 64), ("ic13", 256), ("ic14", 512),
]
var body = Data()
for (t, px) in lightTypes { body += chunk(t, png(px: px, ink: lightInk)) }
body += chunk("info", info("icon"))
// Dark Mode: a single 512 px image, exactly as in the OpenInTerminal-Lite icons.
let dark = chunk("ic09", png(px: 512, ink: darkInk)) + chunk("info", info("icon_512x512~dark"))
body += chunk([0xF2, 0x29, 0x92, 0x8F], dark)
try! chunk("icns", body).write(to: URL(fileURLWithPath: out))
print("Wrote \(out)")
