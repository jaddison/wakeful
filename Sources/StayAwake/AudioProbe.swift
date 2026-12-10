import CoreAudio
import Foundation

struct AudioProcess {
    let pid: pid_t
    let bundleID: String?
    let input: Bool
    let output: Bool
}

/// Reads CoreAudio's per-process state. Needs no microphone permission.
enum AudioProbe {
    static func processes() -> [AudioProcess] {
        let system = AudioObjectID(kAudioObjectSystemObject)
        return objectList(system, kAudioHardwarePropertyProcessObjectList).compactMap { obj in
            guard let pid: pid_t = integer(obj, kAudioProcessPropertyPID) else { return nil }
            let input: UInt32 = integer(obj, kAudioProcessPropertyIsRunningInput) ?? 0
            let output: UInt32 = integer(obj, kAudioProcessPropertyIsRunningOutput) ?? 0
            return AudioProcess(
                pid: pid,
                bundleID: string(obj, kAudioProcessPropertyBundleID),
                input: input != 0,
                output: output != 0
            )
        }
    }

    private static func address(_ selector: AudioObjectPropertySelector) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
    }

    private static func integer<T: FixedWidthInteger>(_ obj: AudioObjectID, _ selector: AudioObjectPropertySelector) -> T? {
        var addr = address(selector)
        var value: T = 0
        var size = UInt32(MemoryLayout<T>.size)
        guard AudioObjectGetPropertyData(obj, &addr, 0, nil, &size, &value) == noErr else { return nil }
        return value
    }

    private static func string(_ obj: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var addr = address(selector)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = withUnsafeMutablePointer(to: &value) {
            AudioObjectGetPropertyData(obj, &addr, 0, nil, &size, $0)
        }
        guard status == noErr, let str = value?.takeRetainedValue() as String?, !str.isEmpty else { return nil }
        return str
    }

    private static func objectList(_ obj: AudioObjectID, _ selector: AudioObjectPropertySelector) -> [AudioObjectID] {
        var addr = address(selector)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(obj, &addr, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(obj, &addr, 0, nil, &size, &ids) == noErr else { return [] }
        return ids
    }
}
