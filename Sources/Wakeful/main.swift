import AppKit

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var controller: Controller!
    private var statusMenu: StatusMenu!
    private let settingsWindow = SettingsWindow()

    func applicationDidFinishLaunching(_ notification: Notification) {
        let settings = Settings()
        controller = Controller(settings: settings)
        statusMenu = StatusMenu(controller: controller) { [weak self] in
            self?.settingsWindow.show(settings: settings)
        }
        controller.onChange = { [weak self] in self?.statusMenu.refresh() }
        controller.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        controller.shutdown()
    }
}

/// `--probe` prints what the app sees once, for checking detection from a terminal.
func probe() {
    let resolver = AppResolver()
    let procs = AudioProbe.processes()
    let names = { (list: [AudioProcess]) -> String in
        let n = Set(list.map { resolver.resolve(pid: $0.pid, coreAudioBundleID: $0.bundleID).name })
        return n.isEmpty ? "none" : n.sorted().joined(separator: ", ")
    }
    print("Microphone:      \(names(procs.filter(\.input)))")
    print("Playing audio:   \(names(procs.filter(\.output)))")
    print("Camera in use:   \(CameraProbe.isInUse())")
    let holders = PowerAssertion.displayHolders().map {
        "\(resolver.resolve(pid: $0.pid, coreAudioBundleID: nil).name) (\($0.reason))"
    }
    print("Display awake:   \(holders.isEmpty ? "none" : holders.joined(separator: ", "))")
}

if CommandLine.arguments.contains("--probe") {
    probe()
    exit(0)
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
