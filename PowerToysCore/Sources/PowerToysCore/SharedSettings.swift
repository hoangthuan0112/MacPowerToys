import Foundation

public enum InputMethod: String, Codable, CaseIterable, Sendable {
    case telex
    case vni
    case viqr
    case simpleTelex
    case mixed
    case custom

    public var displayName: String {
        switch self {
        case .telex: return L10n.core("inputMethod.telex")
        case .vni: return L10n.core("inputMethod.vni")
        case .viqr: return L10n.core("inputMethod.viqr")
        case .simpleTelex: return L10n.core("inputMethod.simpleTelex")
        case .mixed: return L10n.core("inputMethod.mixed")
        case .custom: return L10n.core("inputMethod.custom")
        }
    }
}

public enum CharacterEncoding: String, Codable, CaseIterable, Sendable {
    case unicode
    case vniWindows
    case tcvn3
    case viqr
    case unicodeNFD
    case cp1258

    public var displayName: String {
        switch self {
        case .unicode: return L10n.core("encoding.unicode")
        case .vniWindows: return L10n.core("encoding.vniWindows")
        case .tcvn3: return L10n.core("encoding.tcvn3")
        case .viqr: return L10n.core("encoding.viqr")
        case .unicodeNFD: return L10n.core("encoding.unicodeNFD")
        case .cp1258: return L10n.core("encoding.cp1258")
        }
    }
}

public struct CustomKeyMapping: Codable, Equatable, Sendable {
    public var acute: String
    public var grave: String
    public var hook: String
    public var tilde: String
    public var dot: String
    public var removeTone: String
    public var circumflex: String
    public var horn: String
    public var breve: String
    public var dStroke: String

    public init(
        acute: String = "s",
        grave: String = "f",
        hook: String = "r",
        tilde: String = "x",
        dot: String = "j",
        removeTone: String = "z",
        circumflex: String = "6",
        horn: String = "7",
        breve: String = "8",
        dStroke: String = "9"
    ) {
        self.acute = acute
        self.grave = grave
        self.hook = hook
        self.tilde = tilde
        self.dot = dot
        self.removeTone = removeTone
        self.circumflex = circumflex
        self.horn = horn
        self.breve = breve
        self.dStroke = dStroke
    }
}

public enum TonePlacementStyle: String, Codable, CaseIterable, Sendable {
    case modern
    case traditional

    public var displayName: String {
        switch self {
        case .modern: return L10n.core("toneStyle.modern")
        case .traditional: return L10n.core("toneStyle.traditional")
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

    private enum CodingKeys: String, CodingKey {
        case id, trigger, replacement
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.trigger = try container.decode(String.self, forKey: .trigger)
        self.replacement = try container.decode(String.self, forKey: .replacement)
    }
}

public struct ExcludedApp: Codable, Identifiable, Equatable, Sendable {
    public var id: String
    public var name: String
    /// Off keeps the app in the list but stops the rule from applying to it,
    /// so it can be switched back on without adding it again.
    public var isEnabled: Bool

    public init(id: String, name: String, isEnabled: Bool = true) {
        self.id = id
        self.name = name
        self.isEnabled = isEnabled
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, isEnabled
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decode(String.self, forKey: .id)
        self.name = try container.decode(String.self, forKey: .name)
        // Lists saved before the switch existed, and the community files, have no key.
        self.isEnabled = try container.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        // Written only when off, so exported lists keep the community files' shape.
        if !isEnabled {
            try container.encode(isEnabled, forKey: .isEnabled)
        }
    }
}

/// Shared settings persisted in UserDefaults and synchronized between the main app
/// and the Control Center WidgetKit extension via Darwin notifications.
public final class SharedSettingsStore: @unchecked Sendable {
    public static let shared = SharedSettingsStore()
    /// The defaults suite the app and its widget share. A build can name its own
    /// with `MPTSettingsSuite` in Info.plist: the development build does, so its
    /// settings stay apart from those of the installed release.
    public static let appGroupSuiteName =
        (Bundle.main.object(forInfoDictionaryKey: "MPTSettingsSuite") as? String) ?? "group.com.macpowertoys.shared"
    public static let darwinNotificationName = appGroupSuiteName == "group.com.macpowertoys.shared"
        ? "com.macpowertoys.settingsChanged"
        : "\(appGroupSuiteName).settingsChanged"

    private enum Keys {
        static let isVietnameseEnabled = "powertoys.isVietnameseEnabled"
        static let inputMethod = "powertoys.inputMethod"
        static let characterEncoding = "powertoys.characterEncoding"
        static let customKeyMapping = "powertoys.customKeyMapping"
        static let toneStyle = "powertoys.toneStyle"
        static let macrosEnabled = "powertoys.macrosEnabled"
        static let macros = "powertoys.macros"
        static let excludedApps = "powertoys.excludedApps"
        static let excludeIntegratedTerminals = "powertoys.excludeIntegratedTerminals"
        static let gameModeEnabled = "powertoys.gameModeEnabled"
        static let gameApps = "powertoys.gameApps"
        static let reverseMouseScroll = "powertoys.reverseMouseScroll"
        static let smoothScrollingEnabled = "powertoys.smoothScrollingEnabled"
        static let mouseScrollSpeed = "powertoys.mouseScrollSpeed"
        static let mouseButtonBackForward = "powertoys.mouseButtonBackForward"
        static let dismissedExcludedAppIDs = "powertoys.dismissedExcludedAppIDs"
        static let dismissedGameAppIDs = "powertoys.dismissedGameAppIDs"
        static let autoSyncCommunityEnabled = "powertoys.autoSyncCommunityEnabled"
        static let lastCommunitySyncDate = "powertoys.lastCommunitySyncDate"
        static let keyboardRemapEnabled = "powertoys.keyboardRemapEnabled"
        static let keyboardProfiles = "powertoys.keyboardProfiles"
        static let appliedKeyboardRemapDeviceKeys = "powertoys.appliedKeyboardRemapDeviceKeys"
        static let knownKeyboardNames = "powertoys.knownKeyboardNames"
        static let appLanguage = "powertoys.appLanguage"
        static let appTheme = "powertoys.appTheme"
        static let keepAwakeEnabled = "powertoys.keepAwakeEnabled"
        static let keepAwakeDisplayOn = "powertoys.keepAwakeDisplayOn"
        static let keepAwakeDuration = "powertoys.keepAwakeDuration"
        static let keepAwakeUntil = "powertoys.keepAwakeUntil"
        static let knownKeyboardNamesBeforeLastSync = "powertoys.knownKeyboardNames.beforeLastSync"
        static func syncedIDs(_ list: CommunityList) -> String { "powertoys.syncedIDs.\(list.rawValue)" }
        static func lastSyncAddedIDs(_ list: CommunityList) -> String { "powertoys.lastSyncAddedIDs.\(list.rawValue)" }
        static func dismissedIDs(_ list: CommunityList) -> String {
            switch list {
            case .excludedApps: return dismissedExcludedAppIDs
            case .gameApps: return dismissedGameAppIDs
            case .macros, .keyboards: return "powertoys.dismissedIDs.\(list.rawValue)"
            }
        }
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults? = nil) {
        if let defaults {
            self.defaults = defaults
        } else {
            self.defaults = UserDefaults(suiteName: Self.appGroupSuiteName) ?? .standard
        }
    }

    // MARK: - General

    public var appLanguage: AppLanguage {
        get {
            guard let raw = defaults.string(forKey: Keys.appLanguage),
                  let language = AppLanguage(rawValue: raw) else {
                return .system
            }
            return language
        }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.appLanguage)
            postDarwinNotification()
        }
    }

    public var appTheme: AppTheme {
        get {
            guard let raw = defaults.string(forKey: Keys.appTheme),
                  let theme = AppTheme(rawValue: raw) else {
                return .system
            }
            return theme
        }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.appTheme)
            postDarwinNotification()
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

    public var characterEncoding: CharacterEncoding {
        get {
            guard let raw = defaults.string(forKey: Keys.characterEncoding),
                  let encoding = CharacterEncoding(rawValue: raw) else {
                return .unicode
            }
            return encoding
        }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.characterEncoding)
            postDarwinNotification()
        }
    }

    public var customKeyMapping: CustomKeyMapping {
        get {
            guard let data = defaults.data(forKey: Keys.customKeyMapping),
                  let decoded = try? JSONDecoder().decode(CustomKeyMapping.self, from: data) else {
                return CustomKeyMapping()
            }
            return decoded
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: Keys.customKeyMapping)
                postDarwinNotification()
            }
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
        return excludedApps.contains { $0.id == bundleIdentifier && $0.isEnabled }
    }

    public var excludeIntegratedTerminals: Bool {
        get {
            if defaults.object(forKey: Keys.excludeIntegratedTerminals) == nil { return true }
            return defaults.bool(forKey: Keys.excludeIntegratedTerminals)
        }
        set {
            defaults.set(newValue, forKey: Keys.excludeIntegratedTerminals)
            postDarwinNotification()
        }
    }

    // MARK: - Game Mode

    public var gameModeEnabled: Bool {
        get {
            if defaults.object(forKey: Keys.gameModeEnabled) == nil { return true }
            return defaults.bool(forKey: Keys.gameModeEnabled)
        }
        set {
            defaults.set(newValue, forKey: Keys.gameModeEnabled)
            postDarwinNotification()
        }
    }

    public var gameApps: [ExcludedApp] {
        get {
            guard let data = defaults.data(forKey: Keys.gameApps),
                  let decoded = try? JSONDecoder().decode([ExcludedApp].self, from: data) else {
                return Self.defaultGameApps
            }
            return decoded
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: Keys.gameApps)
                postDarwinNotification()
            }
        }
    }

    public func isGameApp(bundleIdentifier: String?) -> Bool {
        guard let bundleIdentifier, !bundleIdentifier.isEmpty else { return false }
        return gameApps.contains { $0.id == bundleIdentifier && $0.isEnabled }
    }

    // MARK: - Keep Awake

    /// Turning this on starts a new period of `keepAwakeDuration`; turning it off clears the end date.
    /// Setting it here (not in the app) lets the Control Center toggle start a timed period too.
    public var keepAwakeEnabled: Bool {
        get { defaults.bool(forKey: Keys.keepAwakeEnabled) }
        set {
            defaults.set(newValue, forKey: Keys.keepAwakeEnabled)
            if newValue {
                setKeepAwakeUntil(keepAwakeDuration.endDate(from: Date()))
            } else {
                setKeepAwakeUntil(nil)
            }
            postDarwinNotification()
        }
    }

    /// Also keep the display on (otherwise only the system is kept from idle sleep).
    public var keepAwakeDisplayOn: Bool {
        get {
            if defaults.object(forKey: Keys.keepAwakeDisplayOn) == nil { return true }
            return defaults.bool(forKey: Keys.keepAwakeDisplayOn)
        }
        set {
            defaults.set(newValue, forKey: Keys.keepAwakeDisplayOn)
            postDarwinNotification()
        }
    }

    /// Changing the duration while Keep Awake is on restarts the period from now.
    public var keepAwakeDuration: KeepAwakeDuration {
        get { KeepAwakeDuration(rawValue: defaults.integer(forKey: Keys.keepAwakeDuration)) ?? .indefinitely }
        set {
            defaults.set(newValue.rawValue, forKey: Keys.keepAwakeDuration)
            if keepAwakeEnabled {
                setKeepAwakeUntil(newValue.endDate(from: Date()))
            }
            postDarwinNotification()
        }
    }

    /// When the current period ends; nil while off or when it runs indefinitely.
    public var keepAwakeUntil: Date? {
        defaults.object(forKey: Keys.keepAwakeUntil) as? Date
    }

    private func setKeepAwakeUntil(_ date: Date?) {
        if let date {
            defaults.set(date, forKey: Keys.keepAwakeUntil)
        } else {
            defaults.removeObject(forKey: Keys.keepAwakeUntil)
        }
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

    public var smoothScrollingEnabled: Bool {
        get {
            if defaults.object(forKey: Keys.smoothScrollingEnabled) == nil { return true }
            return defaults.bool(forKey: Keys.smoothScrollingEnabled)
        }
        set {
            defaults.set(newValue, forKey: Keys.smoothScrollingEnabled)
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

    // MARK: - External Keyboard Remap

    public var keyboardRemapEnabled: Bool {
        get { defaults.bool(forKey: Keys.keyboardRemapEnabled) }
        set {
            defaults.set(newValue, forKey: Keys.keyboardRemapEnabled)
            postDarwinNotification()
        }
    }

    public var keyboardProfiles: [KeyboardProfile] {
        get {
            guard let data = defaults.data(forKey: Keys.keyboardProfiles),
                  let decoded = try? JSONDecoder().decode([KeyboardProfile].self, from: data) else {
                return []
            }
            return decoded
        }
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                defaults.set(data, forKey: Keys.keyboardProfiles)
                postDarwinNotification()
            }
        }
    }

    /// Device keys that currently carry a mapping pushed by the app. Used to clean up after a crash.
    public var appliedKeyboardRemapDeviceKeys: Set<String> {
        get { Set(defaults.stringArray(forKey: Keys.appliedKeyboardRemapDeviceKeys) ?? []) }
        set { defaults.set(Array(newValue).sorted(), forKey: Keys.appliedKeyboardRemapDeviceKeys) }
    }

    /// Updatable VID:PID → keyboard name map synced from community catalog.
    public var knownKeyboardNames: [String: String] {
        get {
            (defaults.dictionary(forKey: Keys.knownKeyboardNames) as? [String: String]) ?? [:]
        }
        set {
            defaults.set(newValue, forKey: Keys.knownKeyboardNames)
            postDarwinNotification()
        }
    }

    // MARK: - Community Sync & Dismissed IDs

    public var dismissedExcludedAppIDs: Set<String> {
        get { dismissedIDs(for: .excludedApps) }
        set { setDismissedIDs(newValue, for: .excludedApps) }
    }

    public var dismissedGameAppIDs: Set<String> {
        get { dismissedIDs(for: .gameApps) }
        set { setDismissedIDs(newValue, for: .gameApps) }
    }

    /// IDs (bundle IDs, macro triggers or `VID:PID` keys) the user removed; sync never re-adds them.
    public func dismissedIDs(for list: CommunityList) -> Set<String> {
        stringSet(forKey: Keys.dismissedIDs(list))
    }

    public func setDismissedIDs(_ ids: Set<String>, for list: CommunityList) {
        setStringSet(ids, forKey: Keys.dismissedIDs(list))
    }

    /// IDs of items that were added by GitHub sync (not by the user). Used to tell them apart and undo them.
    public func syncedIDs(for list: CommunityList) -> Set<String> {
        stringSet(forKey: Keys.syncedIDs(list))
    }

    public func setSyncedIDs(_ ids: Set<String>, for list: CommunityList) {
        setStringSet(ids, forKey: Keys.syncedIDs(list))
    }

    /// IDs added by the most recent sync of `list`, for "Undo Last Sync".
    public func lastSyncAddedIDs(for list: CommunityList) -> Set<String> {
        stringSet(forKey: Keys.lastSyncAddedIDs(list))
    }

    public func setLastSyncAddedIDs(_ ids: Set<String>, for list: CommunityList) {
        setStringSet(ids, forKey: Keys.lastSyncAddedIDs(list))
    }

    /// Synced keyboard names as they were before the last keyboard catalog sync (`nil` = nothing to undo).
    public var knownKeyboardNamesBeforeLastSync: [String: String]? {
        get { defaults.dictionary(forKey: Keys.knownKeyboardNamesBeforeLastSync) as? [String: String] }
        set { defaults.set(newValue, forKey: Keys.knownKeyboardNamesBeforeLastSync) }
    }

    private func stringSet(forKey key: String) -> Set<String> {
        Set(defaults.stringArray(forKey: key) ?? [])
    }

    private func setStringSet(_ ids: Set<String>, forKey key: String) {
        defaults.set(Array(ids).sorted(), forKey: key)
    }

    public var autoSyncCommunityEnabled: Bool {
        get {
            if defaults.object(forKey: Keys.autoSyncCommunityEnabled) == nil { return true }
            return defaults.bool(forKey: Keys.autoSyncCommunityEnabled)
        }
        set { defaults.set(newValue, forKey: Keys.autoSyncCommunityEnabled) }
    }

    public var lastCommunitySyncDate: Date? {
        get { defaults.object(forKey: Keys.lastCommunitySyncDate) as? Date }
        set { defaults.set(newValue, forKey: Keys.lastCommunitySyncDate) }
    }

    public static let defaultMacros: [MacroEntry] = []

    public static let defaultExcludedApps: [ExcludedApp] = [
        // Terminals & Shells
        ExcludedApp(id: "com.apple.Terminal", name: "Terminal"),
        ExcludedApp(id: "com.googlecode.iterm2", name: "iTerm2"),
        ExcludedApp(id: "dev.warp.Warp-Stable", name: "Warp"),
        ExcludedApp(id: "com.mitchellh.ghostty", name: "Ghostty"),
        ExcludedApp(id: "net.kovidgoyal.kitty", name: "Kitty"),
        ExcludedApp(id: "com.github.wez.wezterm", name: "WezTerm"),
        // Password Managers & Security
        ExcludedApp(id: "com.apple.keychainaccess", name: "Keychain Access"),
        ExcludedApp(id: "com.1password.1password", name: "1Password"),
        ExcludedApp(id: "com.bitwarden.desktop", name: "Bitwarden"),
        // Remote Desktop & Virtual Machines
        ExcludedApp(id: "com.microsoft.rdc.macos", name: "Windows App (Remote Desktop)"),
        ExcludedApp(id: "com.parallels.desktop.console", name: "Parallels Desktop"),
        ExcludedApp(id: "com.vmware.fusion", name: "VMware Fusion"),
        ExcludedApp(id: "com.utmapp.UTM", name: "UTM"),
        // Developer tools
        // Simulator passes key codes to iOS and drops the text of a synthesized key,
        // so a replaced word is erased and never retyped.
        ExcludedApp(id: "com.apple.iphonesimulator", name: "Simulator")
    ]

    public static let defaultGameApps: [ExcludedApp] = [
        ExcludedApp(id: "com.riotgames.LeagueofLegends.LeagueClient", name: "League of Legends (Client)"),
        ExcludedApp(id: "com.riotgames.LeagueofLegends.GameClient", name: "League of Legends (In-Game)")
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
