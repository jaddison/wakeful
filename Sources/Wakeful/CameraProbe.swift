import CoreMediaIO
import Foundation

/// Reports whether any camera is streaming. macOS gives no public way to say which app.
enum CameraProbe {
    static func isInUse() -> Bool {
        let system = CMIOObjectID(kCMIOObjectSystemObject)
        var addr = address(CMIOObjectPropertySelector(kCMIOHardwarePropertyDevices))
        var size: UInt32 = 0
        guard CMIOObjectGetPropertyDataSize(system, &addr, 0, nil, &size) == noErr, size > 0 else { return false }

        var devices = [CMIOObjectID](repeating: 0, count: Int(size) / MemoryLayout<CMIOObjectID>.size)
        var used: UInt32 = 0
        guard CMIOObjectGetPropertyData(system, &addr, 0, nil, size, &used, &devices) == noErr else { return false }

        var runningAddr = address(CMIOObjectPropertySelector(kCMIODevicePropertyDeviceIsRunningSomewhere))
        return devices.contains { device in
            var running: UInt32 = 0
            var got: UInt32 = 0
            let status = CMIOObjectGetPropertyData(
                device, &runningAddr, 0, nil, UInt32(MemoryLayout<UInt32>.size), &got, &running
            )
            return status == noErr && running != 0
        }
    }

    private static func address(_ selector: CMIOObjectPropertySelector) -> CMIOObjectPropertyAddress {
        CMIOObjectPropertyAddress(
            mSelector: selector,
            mScope: CMIOObjectPropertyScope(kCMIOObjectPropertyScopeGlobal),
            mElement: CMIOObjectPropertyElement(kCMIOObjectPropertyElementMain)
        )
    }
}
