// Usage: watch_appearance <folder with light.icns, dark.icns and apply_icon.sh> <app path>
//
// Finder ignores the Dark Mode images inside an app's custom icon, so this small helper runs in
// the background (started at login by a LaunchAgent) and puts on the icon that matches the
// current appearance: at start, whenever Light/Dark Mode changes, and once a minute as a fallback.
import AppKit

@MainActor
final class Watcher {
    let dir: String, app: String
    var applied: String?
    var observation: NSKeyValueObservation?

    init(dir: String, app: String) { self.dir = dir; self.app = app }

    var mode: String {
        NSApp.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? "dark" : "light"
    }

    func update() {
        let mode = self.mode
        guard mode != applied, FileManager.default.fileExists(atPath: app) else { return }
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/zsh")
        p.arguments = ["\(dir)/apply_icon.sh", "\(dir)/\(mode).icns", app]
        do {
            try p.run()
            p.waitUntilExit()
        } catch {
            print("Could not run apply_icon.sh: \(error)")
            return
        }
        if p.terminationStatus == 0 {
            applied = mode
            print("Switched to the \(mode) icon")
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
    FileHandle.standardError.write("usage: watch_appearance <icon folder> <app path>\n".data(using: .utf8)!)
    exit(2)
}
setvbuf(stdout, nil, _IOLBF, 0)   // write each log line to helper.log right away
MainActor.assumeIsolated {
    let application = NSApplication.shared
    application.setActivationPolicy(.prohibited)   // no Dock icon, no menu bar
    let watcher = Watcher(dir: args[1], app: args[2])
    watcher.start()
    application.run()
}
