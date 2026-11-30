import Foundation

/// Maps macOS virtual key codes (`kVK_*`, what `NSEvent`/`CGEvent` report) to HID keyboard usages
/// (what `UserKeyMapping` matches on), with display names.
///
/// Used to turn "press the key you want to remap" into an `HIDKey`, and to post shortcuts.
/// Some PC keys share a virtual key code with an Apple key (Print Screen and F13 both arrive as
/// `kVK_F13`); those PC entries are marked `isPCAlias`: capture prefers them (external keyboards
/// are mostly PC keyboards), display of a key code prefers the Apple name.
public enum MacKeyTable {
    public struct Entry: Sendable {
        public let keyCode: UInt16
        public let key: HIDKey
        public let name: String
        public let isPCAlias: Bool
        public let isModifier: Bool
    }

    private static func k(_ code: UInt16, _ usage: UInt32, _ name: String, pc: Bool = false, mod: Bool = false) -> Entry {
        Entry(keyCode: code, key: .keyboard(usage), name: name, isPCAlias: pc, isModifier: mod)
    }

    public static let entries: [Entry] = [
        // Letters
        k(0x00, 0x04, "A"), k(0x0B, 0x05, "B"), k(0x08, 0x06, "C"), k(0x02, 0x07, "D"),
        k(0x0E, 0x08, "E"), k(0x03, 0x09, "F"), k(0x05, 0x0A, "G"), k(0x04, 0x0B, "H"),
        k(0x22, 0x0C, "I"), k(0x26, 0x0D, "J"), k(0x28, 0x0E, "K"), k(0x25, 0x0F, "L"),
        k(0x2E, 0x10, "M"), k(0x2D, 0x11, "N"), k(0x1F, 0x12, "O"), k(0x23, 0x13, "P"),
        k(0x0C, 0x14, "Q"), k(0x0F, 0x15, "R"), k(0x01, 0x16, "S"), k(0x11, 0x17, "T"),
        k(0x20, 0x18, "U"), k(0x09, 0x19, "V"), k(0x0D, 0x1A, "W"), k(0x07, 0x1B, "X"),
        k(0x10, 0x1C, "Y"), k(0x06, 0x1D, "Z"),
        // Digits
        k(0x12, 0x1E, "1"), k(0x13, 0x1F, "2"), k(0x14, 0x20, "3"), k(0x15, 0x21, "4"),
        k(0x17, 0x22, "5"), k(0x16, 0x23, "6"), k(0x1A, 0x24, "7"), k(0x1C, 0x25, "8"),
        k(0x19, 0x26, "9"), k(0x1D, 0x27, "0"),
        // Editing / whitespace
        k(0x24, 0x28, "Return"), k(0x35, 0x29, "Escape"), k(0x33, 0x2A, "Backspace (Delete)"),
        k(0x30, 0x2B, "Tab"), k(0x31, 0x2C, "Space"),
        // Punctuation
        k(0x1B, 0x2D, "-"), k(0x18, 0x2E, "="), k(0x21, 0x2F, "["), k(0x1E, 0x30, "]"),
        k(0x2A, 0x31, "\\"), k(0x29, 0x33, ";"), k(0x27, 0x34, "'"), k(0x32, 0x35, "`"),
        k(0x2B, 0x36, ","), k(0x2F, 0x37, "."), k(0x2C, 0x38, "/"),
        k(0x0A, 0x64, "§ / Non-US \\"),
        k(0x39, 0x39, "Caps Lock", mod: true),
        // Function keys
        k(0x7A, 0x3A, "F1"), k(0x78, 0x3B, "F2"), k(0x63, 0x3C, "F3"), k(0x76, 0x3D, "F4"),
        k(0x60, 0x3E, "F5"), k(0x61, 0x3F, "F6"), k(0x62, 0x40, "F7"), k(0x64, 0x41, "F8"),
        k(0x65, 0x42, "F9"), k(0x6D, 0x43, "F10"), k(0x67, 0x44, "F11"), k(0x6F, 0x45, "F12"),
        // PC keys that macOS reports as F13-F15 / Help / contextual menu
        k(0x69, 0x46, "Print Screen", pc: true), k(0x6B, 0x47, "Scroll Lock", pc: true),
        k(0x71, 0x48, "Pause / Break", pc: true), k(0x72, 0x49, "Insert", pc: true),
        k(0x6E, 0x65, "Menu (Application)", pc: true),
        k(0x69, 0x68, "F13"), k(0x6B, 0x69, "F14"), k(0x71, 0x6A, "F15"), k(0x6A, 0x6B, "F16"),
        k(0x40, 0x6C, "F17"), k(0x4F, 0x6D, "F18"), k(0x50, 0x6E, "F19"), k(0x5A, 0x6F, "F20"),
        k(0x72, 0x75, "Help"),
        // Navigation
        k(0x73, 0x4A, "Home"), k(0x74, 0x4B, "Page Up"), k(0x75, 0x4C, "Forward Delete"),
        k(0x77, 0x4D, "End"), k(0x79, 0x4E, "Page Down"),
        k(0x7C, 0x4F, "→"), k(0x7B, 0x50, "←"), k(0x7D, 0x51, "↓"), k(0x7E, 0x52, "↑"),
        // Keypad
        k(0x47, 0x53, "Keypad Clear / Num Lock"), k(0x4B, 0x54, "Keypad /"), k(0x43, 0x55, "Keypad *"),
        k(0x4E, 0x56, "Keypad -"), k(0x45, 0x57, "Keypad +"), k(0x4C, 0x58, "Keypad Enter"),
        k(0x53, 0x59, "Keypad 1"), k(0x54, 0x5A, "Keypad 2"), k(0x55, 0x5B, "Keypad 3"),
        k(0x56, 0x5C, "Keypad 4"), k(0x57, 0x5D, "Keypad 5"), k(0x58, 0x5E, "Keypad 6"),
        k(0x59, 0x5F, "Keypad 7"), k(0x5B, 0x60, "Keypad 8"), k(0x5C, 0x61, "Keypad 9"),
        k(0x52, 0x62, "Keypad 0"), k(0x41, 0x63, "Keypad ."), k(0x51, 0x67, "Keypad ="),
        // Modifiers
        k(0x3B, 0xE0, "Left Control (⌃)", mod: true), k(0x38, 0xE1, "Left Shift (⇧)", mod: true),
        k(0x3A, 0xE2, "Left Option (⌥) / Alt", mod: true), k(0x37, 0xE3, "Left Command (⌘) / Win", mod: true),
        k(0x3E, 0xE4, "Right Control (⌃)", mod: true), k(0x3C, 0xE5, "Right Shift (⇧)", mod: true),
        k(0x3D, 0xE6, "Right Option (⌥) / AltGr", mod: true), k(0x36, 0xE7, "Right Command (⌘) / Win", mod: true),
        Entry(keyCode: 0x3F, key: .fn, name: "Fn / Globe 🌐", isPCAlias: false, isModifier: true)
    ]

    /// The HID key a captured virtual key code most likely came from.
    public static func hidKey(forKeyCode keyCode: UInt16) -> HIDKey? {
        let matches = entries.filter { $0.keyCode == keyCode }
        return (matches.first { $0.isPCAlias } ?? matches.first)?.key
    }

    /// The Apple-named key for a key code (F13 rather than Print Screen), used for shortcut keys.
    public static func appleKey(forKeyCode keyCode: UInt16) -> HIDKey? {
        let matches = entries.filter { $0.keyCode == keyCode }
        return (matches.first { !$0.isPCAlias } ?? matches.first)?.key
    }

    public static func keyCode(for key: HIDKey) -> UInt16? {
        entries.first { $0.key == key }?.keyCode
    }

    public static func name(for key: HIDKey) -> String? {
        entries.first { $0.key == key }?.name
    }

    /// Short name for a key code inside a shortcut ("C", "F13", "←").
    public static func shortcutName(forKeyCode keyCode: UInt16) -> String {
        let matches = entries.filter { $0.keyCode == keyCode }
        guard let entry = matches.first(where: { !$0.isPCAlias }) ?? matches.first else {
            return String(format: "Key 0x%02X", keyCode)
        }
        switch entry.keyCode {
        case 0x24: return "↩"
        case 0x35: return "⎋"
        case 0x33: return "⌫"
        case 0x30: return "⇥"
        case 0x31: return "Space"
        case 0x75: return "⌦"
        default: return entry.name
        }
    }

    public static func isModifier(keyCode: UInt16) -> Bool {
        entries.contains { $0.keyCode == keyCode && $0.isModifier }
    }
}

/// A key combination posted through the event tap, e.g. ⌘⇧4.
public struct KeyShortcut: Codable, Hashable, Sendable {
    /// `CGEventFlags` raw values, kept here so the core package needs no CoreGraphics.
    public static let shiftFlag: UInt64 = 0x20000
    public static let controlFlag: UInt64 = 0x40000
    public static let optionFlag: UInt64 = 0x80000
    public static let commandFlag: UInt64 = 0x100000
    public static let allFlags: UInt64 = shiftFlag | controlFlag | optionFlag | commandFlag

    public var keyCode: UInt16
    public var modifiers: UInt64

    public init(keyCode: UInt16, modifiers: UInt64) {
        self.keyCode = keyCode
        self.modifiers = modifiers & Self.allFlags
    }

    public var displayName: String {
        displayParts.joined()
    }

    /// Modifier symbols in macOS order (⌃⌥⇧⌘) followed by the key, one entry per keycap.
    public var displayParts: [String] {
        var parts: [String] = []
        if modifiers & Self.controlFlag != 0 { parts.append("⌃") }
        if modifiers & Self.optionFlag != 0 { parts.append("⌥") }
        if modifiers & Self.shiftFlag != 0 { parts.append("⇧") }
        if modifiers & Self.commandFlag != 0 { parts.append("⌘") }
        parts.append(MacKeyTable.shortcutName(forKeyCode: keyCode))
        return parts
    }
}

/// What actually gets applied: HID-level remaps per keyboard, plus the shortcut slots the
/// event tap has to translate.
///
/// A key cannot become a key combination at the HID level, so a shortcut rule is split in two:
/// `hidutil` remaps the source key to a spare "slot" key (F20, F19, …) on that keyboard only,
/// and the event tap turns that slot key into the shortcut. Rules that map to the same shortcut
/// share a slot.
public struct KeyboardRemapPlan: Equatable, Sendable {
    public struct Pair: Equatable, Sendable {
        public let from: HIDKey
        public let to: HIDKey

        public init(from: HIDKey, to: HIDKey) {
            self.from = from
            self.to = to
        }
    }

    public var hidPairs: [String: [Pair]] = [:]
    /// Slot virtual key code → shortcut to post.
    public var shortcutSlots: [UInt16: KeyShortcut] = [:]
    /// Shortcut rules left out because every slot was taken.
    public var droppedShortcutRules = 0

    public init() {}
}

public enum KeyboardRemapPlanner {
    /// Spare keys used as slots, least likely to exist on a real keyboard first
    /// (F13-F15 share key codes with Print Screen / Scroll Lock / Pause).
    public static let slotKeys: [HIDKey] = [0x6F, 0x6E, 0x6D, 0x6C, 0x6B, 0x6A, 0x69, 0x68].map(HIDKey.keyboard)

    public static func plan(enabled: Bool, profiles: [KeyboardProfile]) -> KeyboardRemapPlan {
        var plan = KeyboardRemapPlan()
        guard enabled else { return plan }
        let active = profiles.filter(\.isEnabled)

        // Never use a slot that a plain rule already reads or writes.
        let used = Set(active.flatMap(\.effectiveRules).filter { $0.shortcut == nil }.flatMap { [$0.from, $0.to] })
        var freeSlots = slotKeys.filter { !used.contains($0) }
        var slotForShortcut: [KeyShortcut: HIDKey] = [:]

        for profile in active {
            var pairs: [KeyboardRemapPlan.Pair] = []
            for rule in profile.effectiveRules {
                guard let shortcut = rule.shortcut else {
                    pairs.append(.init(from: rule.from, to: rule.to))
                    continue
                }
                let slot: HIDKey
                if let existing = slotForShortcut[shortcut] {
                    slot = existing
                } else if !freeSlots.isEmpty {
                    slot = freeSlots.removeFirst()
                    slotForShortcut[shortcut] = slot
                    if let code = MacKeyTable.keyCode(for: slot) {
                        plan.shortcutSlots[code] = shortcut
                    }
                } else {
                    plan.droppedShortcutRules += 1
                    continue
                }
                pairs.append(.init(from: rule.from, to: slot))
            }
            if !pairs.isEmpty {
                plan.hidPairs[profile.deviceKey] = pairs
            }
        }
        return plan
    }
}
