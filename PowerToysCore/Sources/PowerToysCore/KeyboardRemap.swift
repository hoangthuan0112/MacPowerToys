import Foundation

/// A key addressable by macOS `UserKeyMapping` (HID usage page + usage ID).
public struct HIDKey: Codable, Hashable, Identifiable, Sendable {
    public var usagePage: UInt32
    public var usage: UInt32

    public init(usagePage: UInt32, usage: UInt32) {
        self.usagePage = usagePage
        self.usage = usage
    }

    public static func keyboard(_ usage: UInt32) -> HIDKey {
        HIDKey(usagePage: 0x07, usage: usage)
    }

    /// Encoded value used by `hidutil` / `IOHIDEventSystemClient`: `(page << 32) | usage`.
    public var encoded: UInt64 {
        (UInt64(usagePage) << 32) | UInt64(usage)
    }

    public var id: UInt64 { encoded }

    public var displayName: String {
        HIDKey.catalog.first { $0.key == self }?.name
            ?? String(format: "Usage 0x%02X:0x%02X", usagePage, usage)
    }

    // MARK: - Common keys

    public static let capsLock = keyboard(0x39)
    public static let escape = keyboard(0x29)
    public static let tab = keyboard(0x2B)
    public static let backspace = keyboard(0x2A)
    public static let returnKey = keyboard(0x28)
    public static let printScreen = keyboard(0x46)
    public static let scrollLock = keyboard(0x47)
    public static let pause = keyboard(0x48)
    public static let insert = keyboard(0x49)
    public static let home = keyboard(0x4A)
    public static let pageUp = keyboard(0x4B)
    public static let deleteForward = keyboard(0x4C)
    public static let end = keyboard(0x4D)
    public static let pageDown = keyboard(0x4E)
    public static let application = keyboard(0x65) // Windows "Menu" key
    public static let f13 = keyboard(0x68)
    public static let f14 = keyboard(0x69)
    public static let f15 = keyboard(0x6A)
    public static let f16 = keyboard(0x6B)
    public static let f17 = keyboard(0x6C)
    public static let f18 = keyboard(0x6D)
    public static let f19 = keyboard(0x6E)
    public static let leftControl = keyboard(0xE0)
    public static let leftShift = keyboard(0xE1)
    public static let leftOption = keyboard(0xE2)
    public static let leftCommand = keyboard(0xE3)
    public static let rightControl = keyboard(0xE4)
    public static let rightShift = keyboard(0xE5)
    public static let rightOption = keyboard(0xE6)
    public static let rightCommand = keyboard(0xE7)
    public static let fn = HIDKey(usagePage: 0xFF, usage: 0x03) // Apple vendor page: Fn / Globe

    public static let catalog: [(key: HIDKey, name: String)] = [
        (leftCommand, "Left Command (⌘) / Win"),
        (rightCommand, "Right Command (⌘) / Win"),
        (leftOption, "Left Option (⌥) / Alt"),
        (rightOption, "Right Option (⌥) / AltGr"),
        (leftControl, "Left Control (⌃)"),
        (rightControl, "Right Control (⌃)"),
        (leftShift, "Left Shift (⇧)"),
        (rightShift, "Right Shift (⇧)"),
        (fn, "Fn / Globe 🌐"),
        (capsLock, "Caps Lock"),
        (escape, "Escape"),
        (tab, "Tab"),
        (backspace, "Backspace (Delete)"),
        (returnKey, "Return"),
        (deleteForward, "Forward Delete"),
        (insert, "Insert"),
        (home, "Home"),
        (end, "End"),
        (pageUp, "Page Up"),
        (pageDown, "Page Down"),
        (printScreen, "Print Screen"),
        (scrollLock, "Scroll Lock"),
        (pause, "Pause / Break"),
        (application, "Menu (Application)"),
        (f13, "F13"),
        (f14, "F14"),
        (f15, "F15"),
        (f16, "F16"),
        (f17, "F17"),
        (f18, "F18"),
        (f19, "F19")
    ]
}

public struct KeyRemapRule: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var from: HIDKey
    public var to: HIDKey

    public init(id: UUID = UUID(), from: HIDKey, to: HIDKey) {
        self.id = id
        self.from = from
        self.to = to
    }
}

/// Per-keyboard remap profile, keyed by `vendorID:productID`.
public struct KeyboardProfile: Codable, Hashable, Identifiable, Sendable {
    public var deviceKey: String
    public var deviceName: String
    public var isEnabled: Bool
    public var rules: [KeyRemapRule]

    public var id: String { deviceKey }

    public init(deviceKey: String, deviceName: String, isEnabled: Bool = true, rules: [KeyRemapRule] = []) {
        self.deviceKey = deviceKey
        self.deviceName = deviceName
        self.isEnabled = isEnabled
        self.rules = rules
    }

    public static func deviceKey(vendorID: Int, productID: Int) -> String {
        "\(vendorID):\(productID)"
    }

    /// Rules that will actually be sent: identity rules dropped, last rule wins per source key.
    public var effectiveRules: [KeyRemapRule] {
        var seen = Set<HIDKey>()
        var result: [KeyRemapRule] = []
        for rule in rules.reversed() where rule.from != rule.to {
            if seen.insert(rule.from).inserted {
                result.append(rule)
            }
        }
        return result.reversed()
    }
}

public struct KeyboardRemapPreset: Identifiable, Sendable {
    public let id: String
    private let nameKey: String
    public let rules: [(from: HIDKey, to: HIDKey)]

    public var name: String {
        L10n.core(nameKey)
    }

    public func makeRules() -> [KeyRemapRule] {
        rules.map { KeyRemapRule(from: $0.from, to: $0.to) }
    }

    public static let all: [KeyboardRemapPreset] = [
        KeyboardRemapPreset(
            id: "windows-layout",
            nameKey: "preset.windowsLayout",
            rules: [
                (.leftOption, .leftCommand),
                (.leftCommand, .leftOption),
                (.rightOption, .rightCommand),
                (.rightCommand, .rightOption)
            ]
        ),
        KeyboardRemapPreset(
            id: "caps-escape",
            nameKey: "preset.capsEscape",
            rules: [(.capsLock, .escape)]
        ),
        KeyboardRemapPreset(
            id: "caps-control",
            nameKey: "preset.capsControl",
            rules: [(.capsLock, .leftControl)]
        ),
        KeyboardRemapPreset(
            id: "menu-fn",
            nameKey: "preset.menuFn",
            rules: [(.application, .fn)]
        )
    ]
}

/// Builds the JSON arguments passed to `hidutil property --matching ... --set ...`.
public enum KeyboardRemapEncoder {
    public static func matchingJSON(vendorID: Int, productID: Int) -> String {
        "{\"VendorID\":\(vendorID),\"ProductID\":\(productID)}"
    }

    public static func userKeyMappingJSON(_ rules: [KeyRemapRule]) -> String {
        let items = rules.map {
            "{\"HIDKeyboardModifierMappingSrc\":\($0.from.encoded),\"HIDKeyboardModifierMappingDst\":\($0.to.encoded)}"
        }
        return "{\"UserKeyMapping\":[\(items.joined(separator: ","))]}"
    }
}
