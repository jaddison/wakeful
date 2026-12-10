import AppKit

/// Menu bar item. Click for controls; Option-click for what's using the mic, camera and display.
final class StatusMenu: NSObject, NSMenuDelegate {
    private static let activeColor = NSColor.systemGreen

    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let menu = NSMenu()
    private let controller: Controller
    private let openSettings: () -> Void
    private let statusRows = [NSMenuItem(), NSMenuItem()]
    private var isOpen = false
    private var showingInfo = false
    private var iconName = ""

    init(controller: Controller, openSettings: @escaping () -> Void) {
        self.controller = controller
        self.openSettings = openSettings
        super.init()
        menu.delegate = self
        menu.autoenablesItems = false
        statusRows.forEach { $0.isEnabled = false }
        item.menu = menu
        refresh()
    }

    func refresh() {
        updateIcon()
        if isOpen && !showingInfo { updateStatusRows() }
    }

    // MARK: NSMenuDelegate

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        showingInfo = NSEvent.modifierFlags.contains(.option)
        if showingInfo { buildInfoMenu() } else { buildMainMenu() }
    }

    func menuWillOpen(_ menu: NSMenu) { isOpen = true }
    func menuDidClose(_ menu: NSMenu) { isOpen = false }

    // MARK: Menus

    private func buildMainMenu() {
        updateStatusRows()
        statusRows.forEach(menu.addItem)
        menu.addItem(.separator())

        add("Keep Awake During Calls", #selector(toggleAuto)).state = controller.settings.autoEnabled ? .on : .off
        menu.addItem(.separator())

        if controller.manualActive {
            add("Turn Off Keep Awake", #selector(stopManual))
        }
        add("Keep Awake Until Turned Off", #selector(startManual)).tag = 0
        for minutes in controller.settings.timerOptions {
            add("Keep Awake for \(label(minutes: minutes))", #selector(startManual)).tag = minutes
        }
        menu.addItem(.separator())

        add("Settings…", #selector(showSettings), key: ",")
        add("Quit Stay Awake", #selector(quit), key: "q")
    }

    private func buildInfoMenu() {
        let settings = controller.settings

        menu.addItem(.sectionHeader(title: "Microphone"))
        if controller.micApps.isEmpty {
            row("Not in use")
        } else {
            for app in controller.micApps {
                row(app.name + (settings.isWatched(app.id) ? "" : " (not watched)"), icon: app.icon)
            }
        }

        menu.addItem(.sectionHeader(title: "Camera"))
        row(controller.cameraOn ? "In use (macOS doesn't say which app)" : "Not in use")

        menu.addItem(.sectionHeader(title: "Playing Audio"))
        if controller.outputApps.isEmpty {
            row("Nothing")
        } else {
            controller.outputApps.forEach { row($0.name, icon: $0.icon) }
        }

        menu.addItem(.sectionHeader(title: "Keeping Display Awake"))
        let holders = controller.displayHolders()
        if holders.isEmpty {
            row("Nothing")
        } else {
            for h in holders {
                row(h.reason.isEmpty ? h.app.name : "\(h.app.name) — \(h.reason)", icon: h.app.icon)
            }
        }

        menu.addItem(.separator())
        add("Settings…", #selector(showSettings), key: ",")
        add("Quit Stay Awake", #selector(quit), key: "q")
    }

    @discardableResult
    private func add(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.target = self
        menu.addItem(i)
        return i
    }

    private func row(_ title: String, icon: NSImage? = nil) {
        let i = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        if let icon, let small = icon.copy() as? NSImage {
            small.size = NSSize(width: 16, height: 16)
            i.image = small
        }
        menu.addItem(i)
    }

    private func updateStatusRows() {
        let lines = controller.statusLines()
        for (i, row) in statusRows.enumerated() {
            row.isHidden = i >= lines.count
            if i < lines.count { row.title = lines[i] }
        }
    }

    private func updateIcon() {
        let name = controller.manualActive ? "cup.and.saucer.fill"
            : controller.detector.isActive ? "cup.and.heat.waves.fill"
            : "cup.and.saucer"
        if name != iconName, let button = item.button {
            iconName = name
            var image = NSImage(systemSymbolName: name, accessibilityDescription: "Stay Awake")
            if controller.isAwake {
                image = image?.withSymbolConfiguration(.init(paletteColors: [Self.activeColor]))
                image?.isTemplate = false
            } else {
                image?.isTemplate = true
            }
            button.image = image
        }
        item.button?.appearsDisabled = !controller.isAwake && !controller.settings.autoEnabled
        item.button?.toolTip = controller.statusLines().joined(separator: "\n")
    }

    private func label(minutes m: Int) -> String {
        guard m >= 60, m % 60 == 0 else { return "\(m) min" }
        return m == 60 ? "1 hour" : "\(m / 60) hours"
    }

    // MARK: Actions

    @objc private func toggleAuto() {
        controller.settings.autoEnabled.toggle()
        controller.tick()
    }

    @objc private func startManual(_ sender: NSMenuItem) {
        controller.startManual(minutes: sender.tag == 0 ? nil : sender.tag)
    }

    @objc private func stopManual() { controller.stopManual() }
    @objc private func showSettings() { openSettings() }
    @objc private func quit() { NSApp.terminate(nil) }
}
