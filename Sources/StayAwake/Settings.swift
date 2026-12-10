import Foundation

enum WatchMode: String { case all, selected }
enum Trigger: String { case mic, camera, either }
enum AwakeKind: String { case display, system }

final class Settings: ObservableObject {
    static let defaultCallApps: [String: String] = [
        "us.zoom.xos": "Zoom",
        "com.microsoft.teams2": "Microsoft Teams",
        "com.tinyspeck.slackmacgap": "Slack",
        "com.apple.FaceTime": "FaceTime",
        "com.google.Chrome": "Google Chrome",
        "com.apple.Safari": "Safari",
        "com.microsoft.edgemac": "Microsoft Edge",
        "org.mozilla.firefox": "Firefox",
        "com.hnc.Discord": "Discord",
        "Cisco-Systems.Spark": "Webex",
    ]

    private let store = UserDefaults.standard

    @Published var autoEnabled: Bool { didSet { store.set(autoEnabled, forKey: "autoEnabled") } }
    @Published var watchMode: WatchMode { didSet { store.set(watchMode.rawValue, forKey: "watchMode") } }
    @Published var trigger: Trigger { didSet { store.set(trigger.rawValue, forKey: "trigger") } }
    @Published var selectedApps: Set<String> { didSet { store.set(Array(selectedApps), forKey: "selectedApps") } }
    /// Bundle ID → display name. Apps offered in the "selected apps" list.
    @Published var knownApps: [String: String] { didSet { store.set(knownApps, forKey: "knownApps") } }
    @Published var startDelay: Int { didSet { store.set(startDelay, forKey: "startDelay") } }
    @Published var graceSeconds: Int { didSet { store.set(graceSeconds, forKey: "graceSeconds") } }
    @Published var awakeKind: AwakeKind { didSet { store.set(awakeKind.rawValue, forKey: "awakeKind") } }
    @Published var timerOptions: [Int] { didSet { store.set(timerOptions, forKey: "timerOptions") } }

    init() {
        store.register(defaults: [
            "autoEnabled": true,
            "watchMode": WatchMode.all.rawValue,
            "trigger": Trigger.either.rawValue,
            "selectedApps": Array(Self.defaultCallApps.keys),
            "knownApps": Self.defaultCallApps,
            "startDelay": 5,
            "graceSeconds": 120,
            "awakeKind": AwakeKind.display.rawValue,
            "timerOptions": [15, 30, 60, 120],
        ])
        autoEnabled = store.bool(forKey: "autoEnabled")
        watchMode = WatchMode(rawValue: store.string(forKey: "watchMode") ?? "") ?? .all
        trigger = Trigger(rawValue: store.string(forKey: "trigger") ?? "") ?? .either
        selectedApps = Set(store.stringArray(forKey: "selectedApps") ?? [])
        knownApps = store.dictionary(forKey: "knownApps") as? [String: String] ?? Self.defaultCallApps
        startDelay = store.integer(forKey: "startDelay")
        graceSeconds = store.integer(forKey: "graceSeconds")
        awakeKind = AwakeKind(rawValue: store.string(forKey: "awakeKind") ?? "") ?? .display
        timerOptions = store.array(forKey: "timerOptions") as? [Int] ?? [15, 30, 60, 120]
    }

    func isWatched(_ id: String) -> Bool {
        watchMode == .all || selectedApps.contains(id)
    }

    func noteSeen(_ apps: [AppRef]) {
        for app in apps where app.isApp && knownApps[app.id] == nil {
            knownApps[app.id] = app.name
        }
    }

    func addApp(id: String, name: String) {
        knownApps[id] = name
        selectedApps.insert(id)
    }
}
