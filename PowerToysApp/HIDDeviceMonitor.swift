import Foundation
import IOKit.hid

struct ConnectedMouseDevice: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let manufacturer: String?
    let vendorID: Int
    let productID: Int
    let transport: String?
    let isBuiltIn: Bool

    var displayTransport: String {
        switch transport?.lowercased() {
        case "usb":
            return "USB"
        case "bluetooth", "bluetooth low energy":
            return "Bluetooth"
        case let other? where !other.isEmpty:
            return other
        default:
            return "HID"
        }
    }
}

/// Monitors connected HID mouse devices in real time via IOKit (`IOHIDManager`).
/// Only reads device metadata (no input-value capture), so no extra Input Monitoring permission is needed.
@MainActor
final class HIDDeviceMonitor {
    var onDevicesChanged: (([ConnectedMouseDevice]) -> Void)?

    private var manager: IOHIDManager?
    private var activeDevices: [ObjectIdentifier: ConnectedMouseDevice] = [:]

    func start() {
        guard manager == nil else { return }

        let hidManager = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let matching: [[String: Any]] = [
            [
                kIOHIDDeviceUsagePageKey as String: kHIDPage_GenericDesktop,
                kIOHIDDeviceUsageKey as String: kHIDUsage_GD_Mouse
            ],
            [
                kIOHIDDeviceUsagePageKey as String: kHIDPage_GenericDesktop,
                kIOHIDDeviceUsageKey as String: kHIDUsage_GD_Pointer
            ]
        ]
        IOHIDManagerSetDeviceMatchingMultiple(hidManager, matching as CFArray)

        let context = Unmanaged.passUnretained(self).toOpaque()

        IOHIDManagerRegisterDeviceMatchingCallback(hidManager, { context, _, _, device in
            guard let context else { return }
            let monitor = Unmanaged<HIDDeviceMonitor>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated {
                monitor.handleDeviceAdded(device)
            }
        }, context)

        IOHIDManagerRegisterDeviceRemovalCallback(hidManager, { context, _, _, device in
            guard let context else { return }
            let monitor = Unmanaged<HIDDeviceMonitor>.fromOpaque(context).takeUnretainedValue()
            MainActor.assumeIsolated {
                monitor.handleDeviceRemoved(device)
            }
        }, context)

        IOHIDManagerScheduleWithRunLoop(hidManager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        let openResult = IOHIDManagerOpen(hidManager, IOOptionBits(kIOHIDOptionsTypeNone))
        if openResult != kIOReturnSuccess {
            IOHIDManagerUnscheduleFromRunLoop(hidManager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
            return
        }

        self.manager = hidManager

        if let devices = IOHIDManagerCopyDevices(hidManager) as? Set<IOHIDDevice> {
            for device in devices {
                activeDevices[ObjectIdentifier(device)] = Self.makeDeviceInfo(device)
            }
            notifyChanged()
        }
    }

    func stop() {
        guard let hidManager = manager else { return }
        IOHIDManagerUnscheduleFromRunLoop(hidManager, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        IOHIDManagerClose(hidManager, IOOptionBits(kIOHIDOptionsTypeNone))
        manager = nil
        activeDevices.removeAll()
    }

    private func handleDeviceAdded(_ device: IOHIDDevice) {
        activeDevices[ObjectIdentifier(device)] = Self.makeDeviceInfo(device)
        notifyChanged()
    }

    private func handleDeviceRemoved(_ device: IOHIDDevice) {
        activeDevices.removeValue(forKey: ObjectIdentifier(device))
        notifyChanged()
    }

    private func notifyChanged() {
        var seen = Set<String>()
        let externalMice = activeDevices.values
            .filter { !$0.isBuiltIn }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            .filter { seen.insert($0.id).inserted }
        onDevicesChanged?(externalMice)
    }

    private static func makeDeviceInfo(_ device: IOHIDDevice) -> ConnectedMouseDevice {
        let name = (IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let manufacturer = (IOHIDDeviceGetProperty(device, kIOHIDManufacturerKey as CFString) as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let vendorID = (IOHIDDeviceGetProperty(device, kIOHIDVendorIDKey as CFString) as? Int) ?? 0
        let productID = (IOHIDDeviceGetProperty(device, kIOHIDProductIDKey as CFString) as? Int) ?? 0
        let transport = (IOHIDDeviceGetProperty(device, kIOHIDTransportKey as CFString) as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let builtInFlag = (IOHIDDeviceGetProperty(device, kIOHIDBuiltInKey as CFString) as? Bool) ?? false
        let isSPI = transport?.caseInsensitiveCompare("SPI") == .orderedSame
        let isBuiltIn = builtInFlag || isSPI

        let resolvedName = (name?.isEmpty == false) ? name! : "Chuột ngoài"
        let id = "\(vendorID):\(productID):\(resolvedName):\(transport ?? "")"

        return ConnectedMouseDevice(
            id: id,
            name: resolvedName,
            manufacturer: (manufacturer?.isEmpty == false) ? manufacturer : nil,
            vendorID: vendorID,
            productID: productID,
            transport: transport,
            isBuiltIn: isBuiltIn
        )
    }
}
