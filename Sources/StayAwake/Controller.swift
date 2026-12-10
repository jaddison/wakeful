import AppKit

/// Polls mic, camera and speaker state once a second and holds the power assertion.
final class Controller {
    let settings: Settings
    private(set) var detector = CallDetector()
    private(set) var micApps: [AppRef] = []
    private(set) var outputApps: [AppRef] = []
    private(set) var cameraOn = false
    /// `.distantFuture` means until turned off.
    private(set) var manualUntil: Date?
    var onChange: (() -> Void)?

    private let resolver = AppResolver()
    private let assertion = PowerAssertion()
    private var timer: Timer?
    private let ownPID = ProcessInfo.processInfo.processIdentifier

    init(settings: Settings) {
        self.settings = settings
    }

    var manualActive: Bool { manualUntil != nil }
    var isAwake: Bool { manualActive || detector.isActive }

    func start() {
        tick()
        let t = Timer(timeInterval: 1, repeats: true) { [weak self] _ in self?.tick() }
        t.tolerance = 0.2
        // .common so the status line keeps updating while the menu is open.
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func startManual(minutes: Int?) {
        manualUntil = minutes.map { Date().addingTimeInterval(TimeInterval($0 * 60)) } ?? .distantFuture
        tick()
    }

    func stopManual() {
        manualUntil = nil
        tick()
    }

    func shutdown() {
        timer?.invalidate()
        assertion.release()
    }

    func tick() {
        let now = Date()
        let procs = AudioProbe.processes().filter { $0.pid != ownPID }
        resolver.prune(keeping: Set(procs.map(\.pid)))
        micApps = unique(procs.filter(\.input).map { resolver.resolve(pid: $0.pid, coreAudioBundleID: $0.bundleID) })
        outputApps = unique(procs.filter(\.output).map { resolver.resolve(pid: $0.pid, coreAudioBundleID: $0.bundleID) })
        cameraOn = CameraProbe.isInUse()
        settings.noteSeen(micApps)

        if let until = manualUntil, until <= now { manualUntil = nil }

        if settings.autoEnabled {
            let micIDs: Set<String> = settings.trigger == .camera
                ? []
                : Set(micApps.map(\.id).filter(settings.isWatched))
            // Camera use can't be tied to an app, so in selected mode require a selected app to be running.
            let cameraTriggered = settings.trigger != .mic && cameraOn
                && (settings.watchMode == .all || selectedAppRunning())
            detector.update(
                now: now,
                triggeringApps: micIDs,
                cameraTriggered: cameraTriggered,
                outputApps: Set(outputApps.map(\.id)),
                startDelay: TimeInterval(settings.startDelay),
                grace: TimeInterval(settings.graceSeconds)
            )
        } else {
            detector.reset()
        }

        assertion.update(active: isAwake, kind: settings.awakeKind, reason: assertionReason)
        onChange?()
    }

    func statusLines(now: Date = Date()) -> [String] {
        var lines: [String] = []
        if let until = manualUntil {
            lines.append(until == .distantFuture
                ? "On — manual, until turned off"
                : "On — manual, \(format(until.timeIntervalSince(now))) left")
        }
        if detector.isActive {
            if let end = detector.graceEndsAt {
                lines.append("On — call ended, off in \(format(end.timeIntervalSince(now)))")
            } else {
                let names = detector.sessionApps.map(name(for:)).sorted()
                lines.append(names.isEmpty ? "On — camera in use" : "On — call: \(names.joined(separator: ", "))")
            }
        } else if let since = detector.pendingSince {
            let left = max(0, TimeInterval(settings.startDelay) - now.timeIntervalSince(since))
            lines.append("Call detected — on in \(Int(left.rounded(.up))) s")
        }
        if lines.isEmpty {
            lines.append(settings.autoEnabled ? "Idle — watching for calls" : "Off — auto paused")
        }
        return lines
    }

    func displayHolders() -> [(app: AppRef, reason: String)] {
        PowerAssertion.displayHolders().map { (resolver.resolve(pid: $0.pid, coreAudioBundleID: nil), $0.reason) }
    }

    func name(for id: String) -> String {
        (micApps + outputApps).first { $0.id == id }?.name ?? settings.knownApps[id] ?? id
    }

    private var assertionReason: String {
        if detector.isActive {
            let names = detector.sessionApps.map(name(for:)).sorted().joined(separator: ", ")
            return "Stay Awake: on a call\(names.isEmpty ? "" : " (\(names))")"
        }
        return "Stay Awake: manual"
    }

    private func selectedAppRunning() -> Bool {
        NSWorkspace.shared.runningApplications.contains {
            settings.selectedApps.contains($0.bundleIdentifier ?? "")
        }
    }

    private func unique(_ refs: [AppRef]) -> [AppRef] {
        var seen = Set<String>()
        return refs.filter { seen.insert($0.id).inserted }
    }

    private func format(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds.rounded(.up)))
        if s >= 120 { return "\(Int((Double(s) / 60).rounded(.up))) min" }
        return String(format: "%d:%02d", s / 60, s % 60)
    }
}
