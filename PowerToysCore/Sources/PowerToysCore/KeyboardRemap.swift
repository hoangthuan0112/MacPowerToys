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
        MacKeyTable.name(for: self)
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

    /// Keys offered in pickers: the usual remap targets first, then every other known key.
    public static let catalog: [(key: HIDKey, name: String)] = {
        let common = commonKeys
        let commonSet = Set(common)
        let rest = MacKeyTable.entries.map(\.key).filter { !commonSet.contains($0) }
        var seen = Set<HIDKey>()
        return (common + rest).filter { seen.insert($0).inserted }.map { ($0, $0.displayName) }
    }()

    private static let commonKeys: [HIDKey] = [
        leftCommand,
        rightCommand,
        leftOption,
        rightOption,
        leftControl,
        rightControl,
        leftShift,
        rightShift,
        fn,
        capsLock,
        escape,
        tab,
        backspace,
        returnKey,
        deleteForward,
        insert,
        home,
        end,
        pageUp,
        pageDown,
        printScreen,
        scrollLock,
        pause,
        application,
        f13,
        f14,
        f15,
        f16,
        f17,
        f18,
        f19
    ]
}

public struct KeyRemapRule: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var from: HIDKey
    public var to: HIDKey
    /// When set the key sends this combination (through the event tap) and `to` is ignored.
    public var shortcut: KeyShortcut?

    public init(id: UUID = UUID(), from: HIDKey, to: HIDKey) {
        self.id = id
        self.from = from
        self.to = to
    }

    public init(id: UUID = UUID(), from: HIDKey, shortcut: KeyShortcut) {
        self.id = id
        self.from = from
        self.to = from
        self.shortcut = shortcut
    }

    public var targetDisplayName: String {
        shortcut?.displayName ?? to.displayName
    }

    var isIdentity: Bool { shortcut == nil && from == to }
}

/// Per-keyboard remap profile, keyed by `vendorID:productID`.
public struct KeyboardProfile: Codable, Hashable, Identifiable, Sendable {
    public var deviceKey: String
    public var deviceName: String
    public var customName: String?
    public var isEnabled: Bool
    public var rules: [KeyRemapRule]

    public var id: String { deviceKey }

    public init(
        deviceKey: String,
        deviceName: String,
        customName: String? = nil,
        isEnabled: Bool = true,
        rules: [KeyRemapRule] = []
    ) {
        self.deviceKey = deviceKey
        self.deviceName = deviceName
        self.customName = customName
        self.isEnabled = isEnabled
        self.rules = rules
    }

    public static func deviceKey(vendorID: Int, productID: Int) -> String {
        "\(vendorID):\(productID)"
    }

    /// Resolves the user-facing name for a keyboard:
    /// 1. User-defined custom alias (`customName`), if non-empty
    /// 2. Updatable community catalog (`syncedCatalog`), if available
    /// 3. Built-in `VendorID:ProductID` catalog name, if available
    /// 4. Raw HID product name reported by macOS
    public static func resolvedDisplayName(
        rawName: String,
        vendorID: Int,
        productID: Int,
        customName: String?,
        syncedCatalog: [String: String] = [:]
    ) -> String {
        if let custom = customName?.trimmingCharacters(in: .whitespacesAndNewlines), !custom.isEmpty {
            return custom
        }
        if let catalogName = KnownKeyboardCatalog.name(
            vendorID: vendorID,
            productID: productID,
            syncedCatalog: syncedCatalog
        ) {
            return catalogName
        }
        return rawName
    }

    /// Rules that will actually be sent: identity rules dropped, last rule wins per source key.
    public var effectiveRules: [KeyRemapRule] {
        var seen = Set<HIDKey>()
        var result: [KeyRemapRule] = []
        for rule in rules.reversed() where !rule.isIdentity {
            if seen.insert(rule.from).inserted {
                result.append(rule)
            }
        }
        return result.reversed()
    }
}

/// Built-in lookup table for common external keyboards whose USB/HID descriptor
/// reports a generic name (e.g. "Akko keyboard" for multiple Rongyuan-based models).
public enum KnownKeyboardCatalog {
    public static func name(
        vendorID: Int,
        productID: Int,
        syncedCatalog: [String: String] = [:]
    ) -> String? {
        let key = "\(vendorID):\(productID)"
        if let synced = syncedCatalog[key]?.trimmingCharacters(in: .whitespacesAndNewlines), !synced.isEmpty {
            return synced
        }
        return defaultNamesByKey[key]
    }

    public static let defaultNamesByKey: [String: String] = {
        var map = fallbackNamesByKey
        if let url = Bundle.module.url(forResource: "known-keyboards", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let items = try? JSONDecoder().decode([ExcludedApp].self, from: data) {
            for item in items {
                let key = item.id.trimmingCharacters(in: .whitespacesAndNewlines)
                let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
                if !key.isEmpty, !name.isEmpty {
                    map[key] = name
                }
            }
        }
        return map
    }()

    private static let fallbackNamesByKey: [String: String] = [
        "12625:16387": "Akko SPR 75"
    ]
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
        userKeyMappingJSON(pairs: rules.map { KeyboardRemapPlan.Pair(from: $0.from, to: $0.to) })
    }

    public static func userKeyMappingJSON(pairs: [KeyboardRemapPlan.Pair]) -> String {
        let items = pairs.map {
            "{\"HIDKeyboardModifierMappingSrc\":\($0.from.encoded),\"HIDKeyboardModifierMappingDst\":\($0.to.encoded)}"
        }
        return "{\"UserKeyMapping\":[\(items.joined(separator: ","))]}"
    }
}
