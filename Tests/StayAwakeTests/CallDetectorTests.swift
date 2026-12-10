import Foundation
import Testing
@testable import StayAwake

private let t0 = Date(timeIntervalSinceReferenceDate: 0)

private extension CallDetector {
    mutating func step(_ s: Double, mic: Set<String> = [], camera: Bool = false, output: Set<String> = []) {
        update(now: t0.addingTimeInterval(s), triggeringApps: mic, cameraTriggered: camera,
               outputApps: output, startDelay: 5, grace: 120)
    }
}

@Test func waitsForStartDelay() {
    var d = CallDetector()
    for s in 0...4 { d.step(Double(s), mic: ["zoom"]) }
    #expect(!d.isActive)
    #expect(d.pendingSince == t0)
    d.step(5, mic: ["zoom"])
    #expect(d.isActive)
    #expect(d.sessionApps == ["zoom"])
}

@Test func shortBlipsDoNotTurnOn() {
    var d = CallDetector()
    for s in 0...3 { d.step(Double(s), mic: ["siri"]) }
    d.step(4)
    for s in 5...9 { d.step(Double(s), mic: ["siri"]) }
    #expect(!d.isActive)
    d.step(10, mic: ["siri"])
    #expect(d.isActive)
}

@Test func staysOnForGraceThenTurnsOff() {
    var d = CallDetector()
    for s in 0...5 { d.step(Double(s), mic: ["zoom"]) }
    d.step(6)
    #expect(d.isActive)
    #expect(d.graceEndsAt == t0.addingTimeInterval(125))
    d.step(124)
    #expect(d.isActive)
    d.step(125)
    #expect(!d.isActive)
}

@Test func micReturningDuringGraceResumesImmediately() {
    var d = CallDetector()
    for s in 0...5 { d.step(Double(s), mic: ["zoom"]) }
    d.step(60)
    d.step(61, mic: ["zoom"])
    #expect(d.isActive)
    #expect(d.graceEndsAt == nil)
}

@Test func outputFromCallAppKeepsCallOn() {
    var d = CallDetector()
    for s in 0...5 { d.step(Double(s), mic: ["zoom"]) }
    for s in stride(from: 6.0, through: 600, by: 6) { d.step(s, output: ["zoom"]) }
    #expect(d.isActive)
    d.step(601)
    d.step(719)
    #expect(d.isActive)
    d.step(721)
    #expect(!d.isActive)
}

@Test func outputFromOtherAppDoesNotKeepCallOn() {
    var d = CallDetector()
    for s in 0...5 { d.step(Double(s), mic: ["zoom"]) }
    d.step(200, output: ["music"])
    #expect(!d.isActive)
}

@Test func outputAloneNeverTurnsOn() {
    var d = CallDetector()
    for s in 0...20 { d.step(Double(s), output: ["zoom"]) }
    #expect(!d.isActive)
}

@Test func cameraTurnsOn() {
    var d = CallDetector()
    for s in 0...5 { d.step(Double(s), camera: true) }
    #expect(d.isActive)
    #expect(d.sessionApps.isEmpty)
}
