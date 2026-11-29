import Foundation

public enum InputMethod: String, Codable, CaseIterable, Sendable {
    case telex
    case vni

    public var displayName: String {
        switch self {
        case .telex: return "Telex"
        case .vni: return "VNI"
        }
    }
}

public enum TonePlacementStyle: String, Codable, CaseIterable, Sendable {
    case modern
    case traditional

    public var displayName: String {
        switch self {
        case .modern: return "Hiện đại (òa, úy)"
        case .traditional: return "Cổ điển (oà, uý)"
        }
    }
}

public struct MacroEntry: Codable, Identifiable, Equatable, Sendable {
    public var id: UUID
    public var trigger: String
    public var replacement: String

    public init(id: UUID = UUID(), trigger: String, replacement: String) {
        self.id = id
        self.trigger = trigger
        self.replacement = replacement
    }
}

public struct ExcludedApp: Codable, Identifiable, Equatable, Sendable {
    public var id: String
    public var name: String

    public init(id: String, name: String) {
        self.id = id
        self.name = name
    }
}

/// Shared settings persisted in UserDefaults and synchronized between the main app
/// and the Control Center WidgetKit extension via Darwin notifications.
public final class SharedSettingsStore: @unchecked Sendable {
    public static let shared = SharedSettingsStore()
    public static let appGroupSuiteName = "group.com.macpowertoys.shared"
    public static let darwinNotificationName = "com.macpowertoys.settingsChanged"

    private enum Keys {
        static let isVietnameseEnabled = "powertoys.isVietnameseEnabled"
        static let inputMethod = "powertoys.inputMethod"
        static let toneStyle = "powertoys.toneStyle"
        static let macrosEnabled = "powertoys.macrosEnabled"
        static let macros = "powertoys.macros"
        static let excludedApps = "powertoys.excludedApps"
        static let reverseMouseScroll = "powertoys.reverseMouseScroll"
        static let mouseScrollSpeed = "powertoys.mouseScrollSpeed"
        static let mouseButtonBackForward = "powertoys.mouseButtonBackForward"
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults? = nil) {
        if let defaults {
            self.defaults = defaults
        } else {
            self.defaults = UserDefaults(suiteName: Self.appGroupSuiteName) ?? .standard
        }
    }

    // MARK: - Vietnamese IME

    public var isVietnameseEnabled: Bool {
        get {
            if defaults.object(forKey: Keys.isVietnameseEnabled) == nil { return true }
            return defaults.bool(forKey: Keys.isVietnameseEnabled)
        }
        set {
            defaults.set(newValue, forKey: Keys.isVietnameseEnabled)
            postDarwinNotification()
        }
    }

    public var inputMethod: InputMethod {
        get {
            guard let raw = defaults.string(forKey: Keys.inputMethod),
                  let method = InputMethod(rawValue: raw) else {
                return .telex
            }
            return method
        }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.inputMethod)
            postDarwinNotification()
        }
    }

    public var toneStyle: TonePlacementStyle {
        get {
            guard let raw = defaults.string(forKey: Keys.toneStyle),
                  let style = TonePlacementStyle(rawValue: raw) else {
                return .modern
            }
            return style
        }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.toneStyle)
            postDarwinNotification()
        }
    }

    public var macrosEnabled: Bool {
        get {
            if defaults.object(forKey: Keys.macrosEnabled) == nil { return true }
            return defaults.bool(forKey: Keys.macrosEnabled)
        }
        set {
            defaults.set(newValue, forKey: Keys.macrosEnabled)
            postDarwinNotification()
        }
    }

    public var macros: [MacroEntry] {
        get {
            guard let data = defaults.data(forKey: Keys.macros),
                  let decoded = try? JSONDecoder().decode([MacroEntry].self, from: data) else {
                return Self.defaultMacros
            }
            return decoded
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: Keys.macros)
                postDarwinNotification()
            }
        }
    }

    public var excludedApps: [ExcludedApp] {
        get {
            guard let data = defaults.data(forKey: Keys.excludedApps),
                  let decoded = try? JSONDecoder().decode([ExcludedApp].self, from: data) else {
                return Self.defaultExcludedApps
            }
            return decoded
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: Keys.excludedApps)
                postDarwinNotification()
            }
        }
    }

    public func isAppExcluded(bundleIdentifier: String?) -> Bool {
        guard let bundleIdentifier, !bundleIdentifier.isEmpty else { return false }
        return excludedApps.contains { $0.id == bundleIdentifier }
    }

    // MARK: - Mouse Settings

    public var reverseMouseScroll: Bool {
        get {
            if defaults.object(forKey: Keys.reverseMouseScroll) == nil { return true }
            return defaults.bool(forKey: Keys.reverseMouseScroll)
        }
        set {
            defaults.set(newValue, forKey: Keys.reverseMouseScroll)
            postDarwinNotification()
        }
    }

    public var mouseScrollSpeed: Double {
        get {
            let value = defaults.double(forKey: Keys.mouseScrollSpeed)
            return value > 0 ? value : 1.0
        }
        set {
            defaults.set(max(0.25, min(5.0, newValue)), forKey: Keys.mouseScrollSpeed)
            postDarwinNotification()
        }
    }

    public var mouseButtonBackForward: Bool {
        get {
            if defaults.object(forKey: Keys.mouseButtonBackForward) == nil { return true }
            return defaults.bool(forKey: Keys.mouseButtonBackForward)
        }
        set {
            defaults.set(newValue, forKey: Keys.mouseButtonBackForward)
            postDarwinNotification()
        }
    }

    public static let defaultMacros: [MacroEntry] = [
        MacroEntry(trigger: "vn", replacement: "Việt Nam"),
        MacroEntry(trigger: "tks", replacement: "cảm ơn")
    ]

    public static let defaultExcludedApps: [ExcludedApp] = [
        ExcludedApp(id: "com.apple.Terminal", name: "Terminal"),
        ExcludedApp(id: "com.googlecode.iterm2", name: "iTerm2")
    ]

    private func postDarwinNotification() {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(Self.darwinNotificationName as CFString),
            nil,
            nil,
            true
        )
    }
}
