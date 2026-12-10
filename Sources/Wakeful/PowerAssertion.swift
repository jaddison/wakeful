import Foundation
import IOKit.pwr_mgt

/// Same mechanism as `caffeinate -d` / `-i`, held in-process so a crash releases it.
final class PowerAssertion {
    private var assertionID: IOPMAssertionID = 0
    private var current: (kind: AwakeKind, reason: String)?

    func update(active: Bool, kind: AwakeKind, reason: String) {
        guard active else { release(); return }
        if let current, current.kind == kind, current.reason == reason { return }
        release()

        let type = kind == .display ? "PreventUserIdleDisplaySleep" : "PreventUserIdleSystemSleep"
        var id: IOPMAssertionID = 0
        let result = IOPMAssertionCreateWithName(
            type as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), reason as CFString, &id
        )
        if result == kIOReturnSuccess {
            assertionID = id
            current = (kind, reason)
        }
    }

    func release() {
        guard current != nil else { return }
        IOPMAssertionRelease(assertionID)
        current = nil
    }

    /// Every process currently keeping the display awake, with its stated reason.
    static func displayHolders() -> [(pid: pid_t, reason: String)] {
        var unmanaged: Unmanaged<CFDictionary>?
        guard IOPMCopyAssertionsByProcess(&unmanaged) == kIOReturnSuccess,
              let byPID = unmanaged?.takeRetainedValue() as NSDictionary? else { return [] }

        let displayTypes: Set<String> = ["PreventUserIdleDisplaySleep", "NoDisplaySleepAssertion"]
        var holders: [(pid_t, String)] = []
        for (key, value) in byPID {
            guard let pid = (key as? NSNumber)?.int32Value, let list = value as? [[String: Any]] else { continue }
            for a in list where displayTypes.contains(a["AssertType"] as? String ?? "") {
                holders.append((pid, a["AssertName"] as? String ?? ""))
            }
        }
        return holders
    }
}
