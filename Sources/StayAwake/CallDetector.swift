import Foundation

/// Decides whether a call is in progress from per-tick signals.
/// Pure state machine so the timing rules can be tested without hardware.
struct CallDetector {
    private(set) var isActive = false
    /// Apps that triggered the current call. Their speaker output keeps the call alive.
    private(set) var sessionApps: Set<String> = []
    private(set) var graceEndsAt: Date?
    private var triggerSince: Date?
    private var lastSeen: Date?

    var pendingSince: Date? { isActive ? nil : triggerSince }

    mutating func update(
        now: Date,
        triggeringApps: Set<String>,
        cameraTriggered: Bool,
        outputApps: Set<String>,
        startDelay: TimeInterval,
        grace: TimeInterval
    ) {
        let triggered = !triggeringApps.isEmpty || cameraTriggered

        if triggered {
            if triggerSince == nil { triggerSince = now }
            if isActive || now.timeIntervalSince(triggerSince!) >= startDelay {
                isActive = true
                sessionApps.formUnion(triggeringApps)
                lastSeen = now
            }
        } else {
            triggerSince = nil
            // Output can only sustain a call, never start one: chat apps often keep
            // their speaker stream open outside calls.
            if isActive && !sessionApps.isDisjoint(with: outputApps) {
                lastSeen = now
            }
        }

        graceEndsAt = nil
        guard isActive, let lastSeen, lastSeen < now else { return }
        let end = lastSeen.addingTimeInterval(grace)
        if now >= end {
            reset()
        } else {
            graceEndsAt = end
        }
    }

    mutating func reset() {
        self = CallDetector()
    }
}
