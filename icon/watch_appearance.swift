// Usage: watch_appearance <app path> <spare app path>
//
// Finder ignores the Dark Mode images inside an app's custom icon, and it only re-reads a changed
// custom icon after showing the app without one for a moment. So build.sh installs two identical
// copies of the app: the one in /Applications and a spare, one with the black (Light Mode) icon and
// one with the white (Dark Mode) icon. Each copy is marked with the xattr below.
//
// This small helper runs in the background (started at login by a LaunchAgent). When the appearance
// does not match the icon in /Applications, it swaps the two copies in a single atomic rename, so the
// toolbar shows the other icon at once, with nothing in between. It checks at start, whenever
// Light/Dark Mode changes, and once a minute as a fallback.
import AppKit

let markerName = "io.github.okjune.Touch.icon"   // must match $marker in build.sh

func marker(_ path: String) -> String? {
    var buf = [UInt8](repeating: 0, count: 16)
    let n = getxattr(path, markerName, &buf, buf.count, 0, 0)
    return n > 0 ? String(decoding: buf[0..<n], as: UTF8.self) : nil
}

@MainActor
final class Watcher {
    let app: String, spare: String
    var observation: NSKeyValueObservation?

    init(app: String, spare: String) { self.app = app; self.spare = spare }

    var mode: String {
        NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? "dark" : "light"
    }

    func update() {
        let mode = self.mode
        guard marker(app) != mode, marker(spare) == mode else { return }
        if renamex_np(app, spare, UInt32(RENAME_SWAP)) == 0 {
            print("Switched to the \(mode) icon")
        } else {
            print("Could not swap \(app) and \(spare): \(String(cString: strerror(errno)))")
        }
    }

    func start() {
        // Fires when Light/Dark Mode changes, including the automatic switch at sunset and sunrise.
        observation = NSApp.observe(\.effectiveAppearance) { _, _ in
            DispatchQueue.main.async { MainActor.assumeIsolated { self.update() } }
        }
        Timer.scheduledTimer(withTimeInterval: 60, repeats: true) { _ in
            MainActor.assumeIsolated { self.update() }
        }
        update()
    }
}

let args = CommandLine.arguments
guard args.count == 3 else {
    FileHandle.standardError.write("usage: watch_appearance <app path> <spare app path>\n".data(using: .utf8)!)
    exit(2)
}
setvbuf(stdout, nil, _IOLBF, 0)   // write each log line to helper.log right away
MainActor.assumeIsolated {
    let application = NSApplication.shared
    application.setActivationPolicy(.prohibited)   // no Dock icon, no menu bar
    let watcher = Watcher(app: args[1], spare: args[2])
    watcher.start()
    application.run()
}
