import AppKit
import ServiceManagement
import SwiftUI
import UniformTypeIdentifiers

struct SettingsView: View {
    @ObservedObject var settings: Settings
    @State private var timerText = ""
    @State private var loginEnabled = SMAppService.mainApp.status == .enabled
    @State private var loginError: String?

    var body: some View {
        Form {
            Section("Detect calls") {
                Picker("Turn on when", selection: $settings.trigger) {
                    Text("Microphone is in use").tag(Trigger.mic)
                    Text("Camera is in use").tag(Trigger.camera)
                    Text("Either is in use").tag(Trigger.either)
                }
                Picker("Watch", selection: $settings.watchMode) {
                    Text("All apps").tag(WatchMode.all)
                    Text("Selected apps").tag(WatchMode.selected)
                }
                .pickerStyle(.segmented)

                if settings.watchMode == .selected {
                    ForEach(sortedApps, id: \.key) { id, name in
                        Toggle(isOn: selectionBinding(id)) {
                            HStack {
                                Image(nsImage: icon(for: id)).resizable().frame(width: 16, height: 16)
                                Text(name)
                            }
                        }
                    }
                    HStack {
                        Text("Apps seen using the mic are added here automatically.")
                            .font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Button("Add App…", action: addApp)
                    }
                }
            }

            Section("Timing") {
                Stepper(value: $settings.startDelay, in: 0...30) {
                    LabeledContent("Wait before turning on", value: "\(settings.startDelay) s")
                }
                Stepper(value: $settings.graceSeconds, in: 0...600, step: 30) {
                    LabeledContent("Stay on after call ends", value: graceText)
                }
            }

            Section("Keep awake") {
                Picker("Keep awake", selection: $settings.awakeKind) {
                    Text("Display (stops screen lock)").tag(AwakeKind.display)
                    Text("System only (display can sleep and lock)").tag(AwakeKind.system)
                }
                TextField("Timer options (minutes)", text: $timerText)
                    .onChange(of: timerText) { _, text in
                        let values = text.split(separator: ",").compactMap { Int($0.trimmingCharacters(in: .whitespaces)) }
                            .filter { $0 > 0 }
                        if !values.isEmpty { settings.timerOptions = values }
                    }
            }

            Section("General") {
                Toggle("Launch at login", isOn: Binding(get: { loginEnabled }, set: setLaunchAtLogin))
                if let loginError {
                    Text(loginError).font(.caption).foregroundStyle(.red)
                }
            }
        }
        .formStyle(.grouped)
        .frame(width: 480, height: 600)
        .onAppear {
            timerText = settings.timerOptions.map(String.init).joined(separator: ", ")
        }
    }

    private var sortedApps: [(key: String, value: String)] {
        settings.knownApps.sorted { $0.value.localizedCaseInsensitiveCompare($1.value) == .orderedAscending }
    }

    private var graceText: String {
        let s = settings.graceSeconds
        if s == 0 { return "Off" }
        if s < 60 { return "\(s) s" }
        return s % 60 == 0 ? "\(s / 60) min" : "\(s / 60) min \(s % 60) s"
    }

    private func selectionBinding(_ id: String) -> Binding<Bool> {
        Binding(
            get: { settings.selectedApps.contains(id) },
            set: { on in
                if on { settings.selectedApps.insert(id) } else { settings.selectedApps.remove(id) }
            }
        )
    }

    private func icon(for id: String) -> NSImage {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) {
            return NSWorkspace.shared.icon(forFile: url.path)
        }
        return NSWorkspace.shared.icon(for: .application)
    }

    private func addApp() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.allowsMultipleSelection = true
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        guard panel.runModal() == .OK else { return }
        for url in panel.urls {
            guard let id = Bundle(url: url)?.bundleIdentifier else { continue }
            var name = FileManager.default.displayName(atPath: url.path)
            if name.hasSuffix(".app") { name = String(name.dropLast(4)) }
            settings.addApp(id: id, name: name)
        }
    }

    private func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = "Couldn't change login item: \(error.localizedDescription)"
        }
        loginEnabled = SMAppService.mainApp.status == .enabled
    }
}

final class SettingsWindow {
    private var window: NSWindow?

    func show(settings: Settings) {
        if window == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(settings: settings)))
            w.title = "Stay Awake Settings"
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.center()
            window = w
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
        window?.orderFrontRegardless()
    }
}
