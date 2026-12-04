// Usage: watch_appearance <app path> [gap seconds]
//        watch_appearance --write-icons <folder>   (writes light.icns and dark.icns, to look at them)
//
// Finder ignores the Dark Mode images inside an app's custom icon, so this small helper runs in
// the background (started at login by a LaunchAgent that setup.sh writes) and puts on the icon that
// matches the current appearance: at start, as soon as Light/Dark Mode changes, and once a minute
// as a fallback.
//
// The icons are drawn here, on the Mac the helper runs on, from the SF Symbols installed with
// macOS; the app ships no Apple artwork.
import AppKit

// MARK: - Drawing the icons
//
// Two icons that sit well next to the built-in Finder toolbar buttons:
//   light: black (85%) glyph, for Light Mode
//   dark:  white (85%) glyph, for Dark Mode
//   - Shape: the SF Symbol "square.and.pencil", glyph only, no background.
//   - Sharpness: every size (16-1024 px) is drawn separately, with the glyph snapped to the pixel grid.

let symbolName = "square.and.pencil"
let weight = NSFont.Weight.medium
// Height of the glyph's ink relative to the canvas. 0.48 makes it the same size as the
// neighbouring toolbar glyphs (measured on macOS 26/27).
let inkRatio: CGFloat = 0.48
let inks = ["light": NSColor(white: 0, alpha: 0.85), "dark": NSColor(white: 1, alpha: 0.85)]

func symbol(pointSize: CGFloat) -> NSImage {
    NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)!
        .withSymbolConfiguration(.init(pointSize: pointSize, weight: weight))!
}

func bitmap(_ w: Int, _ h: Int) -> NSBitmapImageRep {
    NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
                     hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
}

// Bounds of the painted part (ink) of a symbol image; symbol images carry padding.
func inkBounds(_ img: NSImage) -> NSRect {
    let w = Int(img.size.width * 4), h = Int(img.size.height * 4)
    let rep = bitmap(w, h)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    img.draw(in: NSRect(x: 0, y: 0, width: w, height: h))
    NSGraphicsContext.restoreGraphicsState()
    let bytes = rep.bitmapData!, rowBytes = rep.bytesPerRow
    var x0 = w, x1 = 0, y0 = h, y1 = 0
    for y in 0..<h {
        let row = bytes + y * rowBytes   // rows run from the top
        for x in 0..<w where row[x * 4 + 3] > 25 {   // alpha above 10%
            x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y)
        }
    }
    return NSRect(x: CGFloat(x0) / 4, y: CGFloat(h - 1 - y1) / 4,
                  width: CGFloat(x1 - x0 + 1) / 4, height: CGFloat(y1 - y0 + 1) / 4)
}

func png(px: Int, ink: NSColor) -> Data {
    let S = CGFloat(px)
    // Pick the point size that makes the ink S * inkRatio tall.
    let pt = 100 * (S * inkRatio) / inkBounds(symbol(pointSize: 100)).height
    let glyph = symbol(pointSize: pt)
    let ib = inkBounds(glyph)
    // Center the ink and snap it to whole pixels.
    let x = (S - ib.width) / 2 - ib.minX, y = (S - ib.height) / 2 - ib.minY
    let r = NSRect(x: x.rounded(), y: y.rounded(), width: glyph.size.width, height: glyph.size.height)

    let rep = bitmap(px, px)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    glyph.draw(in: r)
    ink.set()
    NSRect(x: 0, y: 0, width: S, height: S).fill(using: .sourceAtop)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

extension Data {
    mutating func append(be value: UInt32) { Swift.withUnsafeBytes(of: value.bigEndian) { append(contentsOf: $0) } }
    mutating func append(be value: UInt16) { Swift.withUnsafeBytes(of: value.bigEndian) { append(contentsOf: $0) } }
}

func icnsChunk(_ type: String, _ body: Data) -> Data {
    var d = Data(type.utf8)
    d.append(be: UInt32(body.count + 8))
    d.append(body)
    return d
}

/// An .icns file with every size drawn separately.
func icns(ink: NSColor) -> Data {
    let types: [(String, Int)] = [
        ("icp4", 16), ("icp5", 32), ("icp6", 64), ("ic07", 128), ("ic08", 256), ("ic09", 512), ("ic10", 1024),
        ("ic11", 32), ("ic12", 64), ("ic13", 256), ("ic14", 512),
    ]
    var body = Data()
    for (t, px) in types { body += icnsChunk(t, png(px: px, ink: ink)) }
    return icnsChunk("icns", body)
}

/// A resource fork holding one resource: the custom icon, 'icns' ID -16455, the way Finder's
/// Get Info stores it in an "Icon\r" file (the classic Resource Manager format).
func iconResourceFork(_ icon: Data) -> Data {
    let dataOffset: UInt32 = 256, dataLength = UInt32(4 + icon.count)
    let mapOffset = dataOffset + dataLength, mapLength: UInt32 = 50
    var header = Data()
    for v in [dataOffset, mapOffset, dataLength, mapLength] { header.append(be: v) }

    var fork = header
    fork.append(Data(count: Int(dataOffset) - header.count))   // reserved
    fork.append(be: UInt32(icon.count))   // data: length, then the resource
    fork.append(icon)
    fork.append(header)                   // map: copy of the header
    fork.append(be: UInt32(0))            //   next map (in memory)
    fork.append(be: UInt16(0))            //   file reference (in memory)
    fork.append(be: UInt16(0))            //   attributes
    fork.append(be: UInt16(28))           //   offset of the type list
    fork.append(be: UInt16(50))           //   offset of the name list (empty, at the end)
    fork.append(be: UInt16(0))            //   type list: number of types - 1
    fork.append(Data("icns".utf8))        //     type
    fork.append(be: UInt16(0))            //     number of resources - 1
    fork.append(be: UInt16(10))           //     offset of its reference list from the type list
    fork.append(be: UInt16(bitPattern: -16455))   // reference: resource ID
    fork.append(be: UInt16(0xFFFF))       //     no name
    fork.append(be: UInt32(0))            //     attributes (1 byte) + data offset (3 bytes)
    fork.append(be: UInt32(0))            //     handle (in memory)
    return fork
}

// MARK: - Putting the icon on

let kHasCustomIcon: UInt16 = 0x0400   // Finder flag on a folder or app: "use the Icon\r file"
let kIsInvisible: UInt16 = 0x4000     // Finder flag on a file: hidden

/// Turns a Finder flag of a file or folder on or off.
func setFinderFlag(_ path: String, _ flag: UInt16, _ on: Bool) {
    var info = [UInt8](repeating: 0, count: 32)
    _ = getxattr(path, "com.apple.FinderInfo", &info, 32, 0, 0)   // missing: all zero
    var flags = UInt16(info[8]) << 8 | UInt16(info[9])
    flags = on ? flags | flag : flags & ~flag
    info[8] = UInt8(flags >> 8)
    info[9] = UInt8(flags & 0xFF)
    if info.allSatisfy({ $0 == 0 }) {
        removexattr(path, "com.apple.FinderInfo", 0)
    } else {
        setxattr(path, "com.apple.FinderInfo", info, 32, 0, 0)
    }
}

/// Writes an empty, hidden file whose resource fork holds the icon.
func writeIconFile(_ path: String, _ resourceFork: Data) -> Bool {
    let fd = open(path, O_WRONLY | O_CREAT | O_TRUNC, 0o644)
    guard fd >= 0 else { return false }
    close(fd)
    let ok = resourceFork.withUnsafeBytes {
        setxattr(path, "com.apple.ResourceFork", $0.baseAddress, $0.count, 0, 0) == 0
    }
    setFinderFlag(path, kIsInvisible, true)
    return ok
}

@MainActor
final class Watcher {
    let app: String, gap: Double
    let forks: [String: Data]   // resource fork of the "Icon\r" file for each mode
    var applied: String?
    var observation: NSKeyValueObservation?

    init(app: String, gap: Double) {
        self.app = app
        self.gap = gap
        forks = inks.mapValues { iconResourceFork(icns(ink: $0)) }
    }

    /// The appearance from the global setting; it changes before this app's own appearance does.
    var settingMode: String {
        CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
        let style = CFPreferencesCopyAppValue("AppleInterfaceStyle" as CFString, kCFPreferencesAnyApplication) as? String
        return style == "Dark" ? "dark" : "light"
    }

    var appMode: String {
        NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? "dark" : "light"
    }

    func update(_ mode: String, _ why: String) {
        guard FileManager.default.fileExists(atPath: app) else {
            // The app was thrown away without "setup.sh --uninstall": stop for good
            // (the LaunchAgent restarts the helper only after a crash).
            print("\(Date()) \(app) is gone; stopping")
            exit(0)
        }
        guard mode != applied, let fork = forks[mode] else { return }
        let iconFile = app + "/Icon\r"
        // Finder re-reads a custom icon only after it has seen the app without one:
        // take the old icon off, wait `gap` seconds, and put the new one on.
        setFinderFlag(app, kHasCustomIcon, false)
        unlink(iconFile)
        utimes(app, nil)
        usleep(useconds_t(gap * 1_000_000))
        guard writeIconFile(iconFile, fork) else {
            print("Could not write \(iconFile): \(String(cString: strerror(errno)))")
            return
        }
        setFinderFlag(app, kHasCustomIcon, true)
        utimes(app, nil)
        applied = mode
        print("\(Date()) switched to the \(mode) icon (\(why))")
    }

    func start() {
        // The earliest signal: posted the moment Light/Dark Mode changes (also at sunset and sunrise).
        DistributedNotificationCenter.default().addObserver(
            forName: Notification.Name("AppleInterfaceThemeChangedNotification"), object: nil, queue: .main
        ) { _ in
            MainActor.assumeIsolated { self.update(self.settingMode, "notification") }
        }
        // Backups: this app's own appearance, and a check once a minute.
        observation = NSApp.observe(\.effectiveAppearance) { _, _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { self.update(self.appMode, "appearance") } }
        }
        Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in
            MainActor.assumeIsolated { self.update(self.appMode, "timer") }
        }
        update(appMode, "start")
    }
}

// MARK: - Main

let args = CommandLine.arguments
setvbuf(stdout, nil, _IOLBF, 0)   // write each log line to the log right away

if args.count == 3, args[1] == "--write-icons" {
    for (mode, ink) in inks {
        let url = URL(fileURLWithPath: args[2]).appendingPathComponent("\(mode).icns")
        try! icns(ink: ink).write(to: url)
        print("Wrote \(url.path)")
    }
    exit(0)
}
guard args.count == 2 || args.count == 3 else {
    FileHandle.standardError.write("""
        usage: watch_appearance <app path> [gap seconds]
               watch_appearance --write-icons <folder>\n
        """.data(using: .utf8)!)
    exit(2)
}
MainActor.assumeIsolated {
    let application = NSApplication.shared
    application.setActivationPolicy(.prohibited)   // no Dock icon, no menu bar
    let gap = args.count == 3 ? Double(args[2]) ?? 0.2 : 0.2
    let watcher = Watcher(app: args[1], gap: gap)
    watcher.start()
    application.run()
}
