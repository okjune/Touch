// Usage: watch_appearance <folder with light.icon and dark.icon> <app path> [gap seconds]
//
// Finder ignores the Dark Mode images inside an app's custom icon, so this small helper runs in
// the background (started at login by a LaunchAgent) and puts on the icon that matches the
// current appearance: at start, as soon as Light/Dark Mode changes, and once a minute as a fallback.
//
// light.icon and dark.icon are ready-made "Icon\r" files (made by build.sh with Rez), so a switch is
// only a file copy and two Finder-flag changes, done here directly to keep it fast.
import AppKit

let kHasCustomIcon: UInt16 = 0x0400   // Finder flag: "use the Icon\r file as the icon"

/// Turns the custom-icon Finder flag of a file or folder on or off.
func setCustomIconFlag(_ path: String, _ on: Bool) {
    var info = [UInt8](repeating: 0, count: 32)
    _ = getxattr(path, "com.apple.FinderInfo", &info, 32, 0, 0)   // missing: all zero
    var flags = UInt16(info[8]) << 8 | UInt16(info[9])
    flags = on ? flags | kHasCustomIcon : flags & ~kHasCustomIcon
    info[8] = UInt8(flags >> 8)
    info[9] = UInt8(flags & 0xFF)
    if info.allSatisfy({ $0 == 0 }) {
        removexattr(path, "com.apple.FinderInfo", 0)
    } else {
        setxattr(path, "com.apple.FinderInfo", info, 32, 0, 0)
    }
}

@MainActor
final class Watcher {
    let dir: String, app: String, gap: Double
    var applied: String?
    var observation: NSKeyValueObservation?

    init(dir: String, app: String, gap: Double) { self.dir = dir; self.app = app; self.gap = gap }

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
        guard mode != applied, FileManager.default.fileExists(atPath: app) else { return }
        let iconFile = app + "/Icon\r"
        // Finder re-reads a custom icon only after it has seen the app without one:
        // take the old icon off, wait `gap` seconds, and put the new one on.
        setCustomIconFlag(app, false)
        unlink(iconFile)
        utimes(app, nil)
        usleep(useconds_t(gap * 1_000_000))
        guard copyfile("\(dir)/\(mode).icon", iconFile, nil, copyfile_flags_t(COPYFILE_ALL)) == 0 else {
            print("Could not copy \(dir)/\(mode).icon: \(String(cString: strerror(errno)))")
            return
        }
        setCustomIconFlag(app, true)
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

let args = CommandLine.arguments
guard args.count == 3 || args.count == 4 else {
    FileHandle.standardError.write("usage: watch_appearance <icon folder> <app path> [gap seconds]\n".data(using: .utf8)!)
    exit(2)
}
setvbuf(stdout, nil, _IOLBF, 0)   // write each log line to helper.log right away
MainActor.assumeIsolated {
    let application = NSApplication.shared
    application.setActivationPolicy(.prohibited)   // no Dock icon, no menu bar
    let gap = args.count == 4 ? Double(args[3]) ?? 0.2 : 0.2
    let watcher = Watcher(dir: args[1], app: args[2], gap: gap)
    watcher.start()
    application.run()
}
