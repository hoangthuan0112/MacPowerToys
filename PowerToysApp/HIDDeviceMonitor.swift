import Foundation
import IOKit.hid

typealias ConnectedMouseDevice = ConnectedHIDDevice
typealias ConnectedKeyboardDevice = ConnectedHIDDevice

struct ConnectedHIDDevice: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let manufacturer: String?
    let vendorID: Int
    let productID: Int
    let transport: String?
    let isBuiltIn: Bool
    /// Highest usage the device declares on the HID Button page, 0 when the report
    /// descriptor could not be read.
    var buttonUsageMax: Int = 0

    /// Whether the device declares a 4th and 5th button, i.e. the side Back/Forward pair
    /// `InputHookManager` maps (`buttonNumber` 3 and 4).
    ///
    /// Wireless receivers and generic descriptors over-report, so a true value means
    /// "may have"; `buttonUsageMax <= 3` is the reliable half of the test, a device that
    /// certainly has no side buttons.
    var hasSideButtons: Bool { buttonUsageMax >= 4 }

    var deviceKey: String { "\(vendorID):\(productID)" }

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

/// Monitors connected HID mouse and keyboard devices in real time via IOKit (`IOHIDManager`).
/// Only reads device metadata (no input-value capture), so no extra Input Monitoring permission is needed.
@MainActor
final class HIDDeviceMonitor {
    var onDevicesChanged: (([ConnectedMouseDevice]) -> Void)?
    var onKeyboardsChanged: (([ConnectedKeyboardDevice]) -> Void)?

    /// One HID interface. A physical device usually exposes several (keys, media, macro buttons...).
    private struct TrackedDevice {
        let info: ConnectedHIDDevice
        /// Primary usage of this interface is GenericDesktop Mouse or Pointer.
        let isPrimaryMouse: Bool
        /// Primary usage of this interface is GenericDesktop Keyboard.
        let isPrimaryKeyboard: Bool
    }

    private var manager: IOHIDManager?
    private var activeDevices: [ObjectIdentifier: TrackedDevice] = [:]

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
            ],
            [
                kIOHIDDeviceUsagePageKey as String: kHIDPage_GenericDesktop,
                kIOHIDDeviceUsageKey as String: kHIDUsage_GD_Keyboard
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
                activeDevices[ObjectIdentifier(device)] = Self.track(device)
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
        activeDevices[ObjectIdentifier(device)] = Self.track(device)
        notifyChanged()
    }

    private func handleDeviceRemoved(_ device: IOHIDDevice) {
        activeDevices.removeValue(forKey: ObjectIdentifier(device))
        notifyChanged()
    }

    private func notifyChanged() {
        // Classify per physical device (vendorID:productID), not per interface:
        // - keyboards often have a media interface that also declares Mouse/Pointer usages,
        // - gaming mice have a keyboard-primary interface for macro buttons.
        // A device with a mouse-primary interface is a mouse; otherwise a device with a
        // keyboard-primary interface is a keyboard.
        let groups = Dictionary(grouping: activeDevices.values.filter { !$0.info.isBuiltIn }, by: \.info.deviceKey)

        var externalMice: [ConnectedHIDDevice] = []
        var externalKeyboards: [ConnectedHIDDevice] = []
        for interfaces in groups.values {
            // The side buttons may be declared on any interface of a physical device,
            // so the device's capability is the highest button usage across all of them.
            let buttonUsageMax = interfaces.map(\.info.buttonUsageMax).max() ?? 0
            if let mouse = interfaces.first(where: \.isPrimaryMouse) {
                var info = mouse.info
                info.buttonUsageMax = buttonUsageMax
                externalMice.append(info)
            } else if let keyboard = interfaces.first(where: \.isPrimaryKeyboard) {
                externalKeyboards.append(keyboard.info)
            }
        }

        let byName: (ConnectedHIDDevice, ConnectedHIDDevice) -> Bool = {
            $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        onDevicesChanged?(externalMice.sorted(by: byName))
        onKeyboardsChanged?(externalKeyboards.sorted(by: byName))
    }

    private static func track(_ device: IOHIDDevice) -> TrackedDevice {
        let primaryPage = (IOHIDDeviceGetProperty(device, kIOHIDPrimaryUsagePageKey as CFString) as? Int) ?? 0
        let primaryUsage = (IOHIDDeviceGetProperty(device, kIOHIDPrimaryUsageKey as CFString) as? Int) ?? 0
        let isGenericDesktop = primaryPage == kHIDPage_GenericDesktop
        let isPrimaryMouse = isGenericDesktop && (primaryUsage == kHIDUsage_GD_Mouse || primaryUsage == kHIDUsage_GD_Pointer)
        let isPrimaryKeyboard = isGenericDesktop && primaryUsage == kHIDUsage_GD_Keyboard
        let info = makeDeviceInfo(device, fallbackName: isPrimaryKeyboard ? "Bàn phím ngoài" : "Chuột ngoài")
        return TrackedDevice(info: info, isPrimaryMouse: isPrimaryMouse, isPrimaryKeyboard: isPrimaryKeyboard)
    }

    private static func makeDeviceInfo(_ device: IOHIDDevice, fallbackName: String) -> ConnectedHIDDevice {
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

        let resolvedName = (name?.isEmpty == false) ? name! : fallbackName
        let id = "\(vendorID):\(productID):\(resolvedName):\(transport ?? "")"

        return ConnectedHIDDevice(
            id: id,
            name: resolvedName,
            manufacturer: (manufacturer?.isEmpty == false) ? manufacturer : nil,
            vendorID: vendorID,
            productID: productID,
            transport: transport,
            isBuiltIn: isBuiltIn,
            buttonUsageMax: buttonUsageMax(of: device)
        )
    }

    /// Highest Button-page usage in the device's HID report descriptor.
    ///
    /// Reads the descriptor from IOKit rather than walking HID elements:
    /// `IOHIDDeviceCopyMatchingElements` needs the device open, which fails with
    /// `kIOReturnNotPermitted` until Input Monitoring is granted, while this property
    /// is readable right away.
    private static func buttonUsageMax(of device: IOHIDDevice) -> Int {
        guard let descriptor = IOHIDDeviceGetProperty(device, kIOHIDReportDescriptorKey as CFString) as? Data else {
            return 0
        }
        return parseButtonUsageMax(descriptor)
    }

    /// Minimal report-descriptor walk: follows the current Usage Page and records every
    /// Usage / Usage Maximum item that belongs to the Button page.
    static func parseButtonUsageMax(_ descriptor: Data) -> Int {
        let buttonPage = 0x09
        let bytes = [UInt8](descriptor)
        var index = 0
        var usagePage = 0
        var maxUsage = 0

        while index < bytes.count {
            let prefix = bytes[index]
            index += 1

            // A long item carries its own size byte; nothing we need is encoded in one.
            if prefix == 0xFE {
                guard index < bytes.count else { break }
                index += 2 + Int(bytes[index])
                continue
            }

            let sizeCode = Int(prefix & 0x03)
            let size = sizeCode == 3 ? 4 : sizeCode
            let type = Int((prefix >> 2) & 0x03)
            let tag = Int((prefix >> 4) & 0x0F)
            guard index + size <= bytes.count else { break }

            var value = 0
            for offset in 0..<size {
                value |= Int(bytes[index + offset]) << (8 * offset)
            }
            index += size

            switch (type, tag) {
            case (1, 0):
                // Global / Usage Page
                usagePage = value
            case (2, 0), (2, 2):
                // Local / Usage and Usage Maximum. A four-byte usage carries its own
                // page in the high 16 bits and ignores the current Usage Page.
                let page = size == 4 ? (value >> 16) : usagePage
                let usage = size == 4 ? (value & 0xFFFF) : value
                if page == buttonPage { maxUsage = max(maxUsage, usage) }
            default:
                break
            }
        }

        return maxUsage
    }
}
