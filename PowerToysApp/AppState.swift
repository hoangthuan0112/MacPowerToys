import AppKit
import Combine
import Foundation
import PowerToysCore
import UniformTypeIdentifiers
import WidgetKit

@MainActor
final class AppState: ObservableObject {
    @Published var appLanguage: AppLanguage {
        didSet {
            guard !isReloading else { return }
            settings.appLanguage = appLanguage
            ControlCenter.shared.reloadAllControls()
        }
    }
    var effectiveLocale: Locale {
        Locale(identifier: L10n.resolvedLanguageCode(for: appLanguage))
    }
    @Published var isVietnameseEnabled: Bool {
        didSet {
            guard !isReloading else { return }
            settings.isVietnameseEnabled = isVietnameseEnabled
            ControlCenter.shared.reloadAllControls()
        }
    }
    @Published var inputMethod: InputMethod {
        didSet {
            guard !isReloading else { return }
            settings.inputMethod = inputMethod
            hookManager.syncFromSettings()
            ControlCenter.shared.reloadAllControls()
        }
    }
    @Published var characterEncoding: CharacterEncoding {
        didSet {
            guard !isReloading else { return }
            settings.characterEncoding = characterEncoding
            hookManager.syncFromSettings()
        }
    }
    @Published var customKeyMapping: CustomKeyMapping {
        didSet {
            guard !isReloading else { return }
            settings.customKeyMapping = customKeyMapping
            hookManager.syncFromSettings()
        }
    }
    @Published var toneStyle: TonePlacementStyle {
        didSet {
            guard !isReloading else { return }
            settings.toneStyle = toneStyle
            hookManager.syncFromSettings()
        }
    }
    @Published var macrosEnabled: Bool {
        didSet {
            guard !isReloading else { return }
            settings.macrosEnabled = macrosEnabled
            hookManager.syncFromSettings()
        }
    }
    @Published var macros: [MacroEntry] {
        didSet {
            guard !isReloading else { return }
            settings.macros = macros
            hookManager.syncFromSettings()
        }
    }
    @Published var excludedApps: [ExcludedApp] {
        didSet {
            guard !isReloading else { return }
            settings.excludedApps = excludedApps
            hookManager.syncFromSettings()
        }
    }
    @Published var excludeIntegratedTerminals: Bool {
        didSet {
            guard !isReloading else { return }
            settings.excludeIntegratedTerminals = excludeIntegratedTerminals
        }
    }
    @Published var gameModeEnabled: Bool {
        didSet {
            guard !isReloading else { return }
            settings.gameModeEnabled = gameModeEnabled
        }
    }
    @Published var gameApps: [ExcludedApp] {
        didSet {
            guard !isReloading else { return }
            settings.gameApps = gameApps
            hookManager.syncFromSettings()
        }
    }

    // Mouse settings
    @Published var reverseMouseScroll: Bool {
        didSet {
            guard !isReloading else { return }
            settings.reverseMouseScroll = reverseMouseScroll
            ControlCenter.shared.reloadAllControls()
        }
    }
    @Published var smoothScrollingEnabled: Bool {
        didSet {
            guard !isReloading else { return }
            settings.smoothScrollingEnabled = smoothScrollingEnabled
        }
    }
    @Published var mouseScrollSpeed: Double {
        didSet {
            guard !isReloading else { return }
            settings.mouseScrollSpeed = mouseScrollSpeed
        }
    }
    @Published var mouseButtonBackForward: Bool {
        didSet {
            guard !isReloading else { return }
            settings.mouseButtonBackForward = mouseButtonBackForward
        }
    }
    @Published var autoSyncCommunityEnabled: Bool {
        didSet {
            guard !isReloading else { return }
            settings.autoSyncCommunityEnabled = autoSyncCommunityEnabled
        }
    }

    // External keyboard remap
    @Published var keyboardRemapEnabled: Bool {
        didSet {
            guard !isReloading else { return }
            settings.keyboardRemapEnabled = keyboardRemapEnabled
            applyKeyboardRemap()
        }
    }
    @Published var keyboardProfiles: [KeyboardProfile] {
        didSet {
            guard !isReloading else { return }
            settings.keyboardProfiles = keyboardProfiles
            applyKeyboardRemap()
        }
    }
    @Published var knownKeyboardNames: [String: String] {
        didSet {
            guard !isReloading else { return }
            settings.knownKeyboardNames = knownKeyboardNames
        }
    }
    @Published var connectedExternalKeyboards: [ConnectedKeyboardDevice] = []
    @Published var keyboardRemapStatus: String?
    @Published var hasGlobalUserKeyMapping = false
    @Published var isKarabinerRunning = false
    /// Shortcut rules that could not get a slot key (too many distinct shortcuts).
    @Published var droppedShortcutRules = 0
    private var keyCaptureDeviceKey: String?

    @Published var hasAccessibilityPermission: Bool = false
    @Published var connectedExternalMice: [ConnectedMouseDevice] = []
    @Published var isSyncingCommunity: Bool = false
    @Published var communitySyncStatus: String = ""

    private let settings = SharedSettingsStore.shared
    private let hookManager = InputHookManager()
    private let hidMonitor = HIDDeviceMonitor()
    private let keyboardRemapper = KeyboardRemapManager()
    private var terminateObserver: NSObjectProtocol?
    private var darwinObserverRegistered = false
    private var isReloading = false
    private var permissionTimer: Timer?

    init() {
        self.appLanguage = settings.appLanguage
        self.isVietnameseEnabled = settings.isVietnameseEnabled
        self.inputMethod = settings.inputMethod
        self.characterEncoding = settings.characterEncoding
        self.customKeyMapping = settings.customKeyMapping
        self.toneStyle = settings.toneStyle
        self.macrosEnabled = settings.macrosEnabled
        self.macros = settings.macros
        self.excludedApps = settings.excludedApps
        self.excludeIntegratedTerminals = settings.excludeIntegratedTerminals
        self.gameModeEnabled = settings.gameModeEnabled
        self.gameApps = settings.gameApps
        self.reverseMouseScroll = settings.reverseMouseScroll
        self.smoothScrollingEnabled = settings.smoothScrollingEnabled
        self.mouseScrollSpeed = settings.mouseScrollSpeed
        self.mouseButtonBackForward = settings.mouseButtonBackForward
        self.autoSyncCommunityEnabled = settings.autoSyncCommunityEnabled
        self.keyboardRemapEnabled = settings.keyboardRemapEnabled
        self.keyboardProfiles = settings.keyboardProfiles
        self.knownKeyboardNames = settings.knownKeyboardNames
        refreshAccessibilityAndHook()
        setUpKeyboardRemap()
        startHIDMonitoring()
        registerDarwinObserver()
        scheduleAutoSyncIfNeeded()
    }

    private func startHIDMonitoring() {
        hidMonitor.onDevicesChanged = { [weak self] devices in
            self?.connectedExternalMice = devices
        }
        hidMonitor.onKeyboardsChanged = { [weak self] keyboards in
            guard let self else { return }
            self.connectedExternalKeyboards = keyboards
            self.applyKeyboardRemap()
        }
        hidMonitor.start()
    }

    func refreshAccessibilityAndHook(prompt: Bool = false) {
        let trusted = InputHookManager.hasAccessibilityPermission(prompt: prompt)
        hasAccessibilityPermission = trusted
        if trusted {
            permissionTimer?.invalidate()
            permissionTimer = nil
            _ = hookManager.start()
        } else {
            hookManager.stop()
            startPermissionPollingIfNeeded()
        }
    }

    private func startPermissionPollingIfNeeded() {
        guard permissionTimer == nil else { return }
        permissionTimer = Timer.scheduledTimer(withTimeInterval: 1.5, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if InputHookManager.hasAccessibilityPermission(prompt: false) {
                    self.refreshAccessibilityAndHook(prompt: false)
                }
            }
        }
    }

    func reloadFromSharedSettings() {
        isReloading = true
        defer { isReloading = false }
        appLanguage = settings.appLanguage
        isVietnameseEnabled = settings.isVietnameseEnabled
        inputMethod = settings.inputMethod
        characterEncoding = settings.characterEncoding
        customKeyMapping = settings.customKeyMapping
        toneStyle = settings.toneStyle
        macrosEnabled = settings.macrosEnabled
        macros = settings.macros
        excludedApps = settings.excludedApps
        excludeIntegratedTerminals = settings.excludeIntegratedTerminals
        gameModeEnabled = settings.gameModeEnabled
        gameApps = settings.gameApps
        reverseMouseScroll = settings.reverseMouseScroll
        smoothScrollingEnabled = settings.smoothScrollingEnabled
        mouseScrollSpeed = settings.mouseScrollSpeed
        mouseButtonBackForward = settings.mouseButtonBackForward
        autoSyncCommunityEnabled = settings.autoSyncCommunityEnabled
        keyboardRemapEnabled = settings.keyboardRemapEnabled
        keyboardProfiles = settings.keyboardProfiles
        knownKeyboardNames = settings.knownKeyboardNames
        hookManager.syncFromSettings()
        applyKeyboardRemap()
    }

    // MARK: - External Keyboard Remap

    private func setUpKeyboardRemap() {
        keyboardRemapper.onStatusChanged = { [weak self] status in
            self?.keyboardRemapStatus = status
        }
        terminateObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                // Prototype policy: mappings only live while the app runs.
                self?.keyboardRemapper.clearAllSynchronously()
            }
        }
        refreshKeyboardRemapConflicts()
    }

    func refreshKeyboardRemapConflicts() {
        isKarabinerRunning = KeyboardRemapManager.isKarabinerRunning()
        Task.detached(priority: .utility) { [weak self] in
            let hasGlobal = KeyboardRemapManager.hasGlobalUserKeyMapping()
            await MainActor.run { self?.hasGlobalUserKeyMapping = hasGlobal }
        }
    }

    private func applyKeyboardRemap() {
        // While a key is being captured for a keyboard, its mapping is lifted so the physical key
        // (not its remapped result) is what reaches the app.
        let profiles = keyboardProfiles.map { profile in
            var profile = profile
            if profile.deviceKey == keyCaptureDeviceKey { profile.isEnabled = false }
            return profile
        }
        let plan = KeyboardRemapPlanner.plan(enabled: keyboardRemapEnabled, profiles: profiles)
        keyboardRemapper.apply(plan: plan, keyboards: connectedExternalKeyboards)
        hookManager.shortcutSlots = plan.shortcutSlots
        droppedShortcutRules = plan.droppedShortcutRules
    }

    /// Lifts the mapping of `keyboard` while the user presses a key to capture it.
    func beginKeyCapture(for keyboard: ConnectedKeyboardDevice) {
        keyCaptureDeviceKey = keyboard.deviceKey
        applyKeyboardRemap()
    }

    /// Records the next shortcut through the event tap. Returns false when the tap isn't running
    /// (no Accessibility permission); the caller then falls back to an in-app monitor.
    func beginShortcutCapture(_ handler: @escaping (UInt16, UInt64) -> Void) -> Bool {
        guard hookManager.isRunning else { return false }
        hookManager.shortcutCaptureHandler = handler
        return true
    }

    func endShortcutCapture() {
        hookManager.shortcutCaptureHandler = nil
    }

    func endKeyCapture() {
        guard keyCaptureDeviceKey != nil else { return }
        keyCaptureDeviceKey = nil
        applyKeyboardRemap()
    }

    func reapplyKeyboardRemap() {
        keyboardRemapper.reapplyAll()
    }

    func profile(for keyboard: ConnectedKeyboardDevice) -> KeyboardProfile? {
        keyboardProfiles.first { $0.deviceKey == keyboard.deviceKey }
    }

    func displayName(for keyboard: ConnectedKeyboardDevice) -> String {
        KeyboardProfile.resolvedDisplayName(
            rawName: keyboard.name,
            vendorID: keyboard.vendorID,
            productID: keyboard.productID,
            customName: profile(for: keyboard)?.customName,
            syncedCatalog: knownKeyboardNames
        )
    }

    func renameKeyboard(_ keyboard: ConnectedKeyboardDevice, customName: String?) {
        let trimmed = customName?.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolved = (trimmed?.isEmpty == false) ? trimmed : nil
        updateProfile(for: keyboard) { profile in
            profile.customName = resolved
        }
    }

    func updateProfile(for keyboard: ConnectedKeyboardDevice, _ mutate: (inout KeyboardProfile) -> Void) {
        let index = keyboardProfiles.firstIndex(where: { $0.deviceKey == keyboard.deviceKey })
        var profile = index.map { keyboardProfiles[$0] }
            ?? KeyboardProfile(deviceKey: keyboard.deviceKey, deviceName: keyboard.name)
        let wasActive = Self.isActive(profile)
        mutate(&profile)

        // Turning a keyboard on (or giving it its first rule) should take effect right away,
        // even if the global switch is still off. The global switch stays a quick "pause all".
        if !wasActive && Self.isActive(profile) && !keyboardRemapEnabled {
            keyboardRemapEnabled = true
        }

        if let index {
            keyboardProfiles[index] = profile
        } else {
            keyboardProfiles.append(profile)
        }
    }

    private static func isActive(_ profile: KeyboardProfile) -> Bool {
        profile.isEnabled && !profile.effectiveRules.isEmpty
    }

    func resetKeyboard(_ keyboard: ConnectedKeyboardDevice) {
        keyboardProfiles.removeAll { $0.deviceKey == keyboard.deviceKey }
        keyboardRemapper.reset(keyboard: keyboard)
    }

    // MARK: - List Management & Community Sync

    enum AppListKind {
        case excluded
        case game
    }

    func addApp(id: String, name: String, kind: AppListKind) {
        let trimmedID = id.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedID.isEmpty else { return }
        let entry = ExcludedApp(id: trimmedID, name: trimmedName.isEmpty ? trimmedID : trimmedName)

        switch kind {
        case .excluded:
            guard !excludedApps.contains(where: { $0.id == trimmedID }) else { return }
            excludedApps.append(entry)
            var dismissed = settings.dismissedExcludedAppIDs
            dismissed.remove(trimmedID)
            settings.dismissedExcludedAppIDs = dismissed
        case .game:
            guard !gameApps.contains(where: { $0.id == trimmedID }) else { return }
            gameApps.append(entry)
            var dismissed = settings.dismissedGameAppIDs
            dismissed.remove(trimmedID)
            settings.dismissedGameAppIDs = dismissed
        }
    }

    func removeApp(id: String, kind: AppListKind) {
        switch kind {
        case .excluded:
            excludedApps.removeAll { $0.id == id }
            var dismissed = settings.dismissedExcludedAppIDs
            dismissed.insert(id)
            settings.dismissedExcludedAppIDs = dismissed
        case .game:
            gameApps.removeAll { $0.id == id }
            var dismissed = settings.dismissedGameAppIDs
            dismissed.insert(id)
            settings.dismissedGameAppIDs = dismissed
        }
    }

    private func scheduleAutoSyncIfNeeded() {
        guard autoSyncCommunityEnabled else { return }
        let lastSync = settings.lastCommunitySyncDate ?? .distantPast
        guard Date().timeIntervalSince(lastSync) >= 86_400 else { return }
        Task { @MainActor [weak self] in
            await self?.syncCommunityLists(includeMacroPresets: false)
        }
    }

    func syncCommunityLists(includeMacroPresets: Bool = false) async {
        guard !isSyncingCommunity else { return }
        isSyncingCommunity = true
        defer { isSyncingCommunity = false }

        do {
            async let excludedData = fetchData(from: CommunitySync.excludedAppsURL)
            async let gameData = fetchData(from: CommunitySync.gameAppsURL)

            let remoteExcluded = try CommunitySync.decodeApps(from: await excludedData)
            let remoteGames = try CommunitySync.decodeApps(from: await gameData)

            let excludedMerge = CommunitySync.mergeApps(
                existing: excludedApps,
                incoming: remoteExcluded,
                dismissedIDs: settings.dismissedExcludedAppIDs
            )
            if excludedMerge.addedCount > 0 {
                excludedApps = excludedMerge.merged
            }

            let gameMerge = CommunitySync.mergeApps(
                existing: gameApps,
                incoming: remoteGames,
                dismissedIDs: settings.dismissedGameAppIDs
            )
            if gameMerge.addedCount > 0 {
                gameApps = gameMerge.merged
            }

            var macroAdded = 0
            if includeMacroPresets {
                let macroData = try await fetchData(from: CommunitySync.macroPresetsURL)
                let remoteMacros = try CommunitySync.decodeMacros(from: macroData)
                let macroMerge = CommunitySync.mergeMacros(existing: macros, incoming: remoteMacros)
                if macroMerge.addedCount > 0 {
                    macros = macroMerge.merged
                }
                macroAdded = macroMerge.addedCount
            }

            var keyboardsUpdated = 0
            if let keyboardData = try? await fetchData(from: CommunitySync.knownKeyboardsURL),
               let remoteKeyboards = try? CommunitySync.decodeKnownKeyboards(from: keyboardData) {
                let keyboardMerge = CommunitySync.mergeKnownKeyboards(
                    existing: knownKeyboardNames,
                    incoming: remoteKeyboards
                )
                if keyboardMerge.updatedCount > 0 {
                    knownKeyboardNames = keyboardMerge.merged
                }
                keyboardsUpdated = keyboardMerge.updatedCount
            }

            settings.lastCommunitySyncDate = Date()

            var parts: [String] = []
            if excludedMerge.addedCount > 0 { parts.append(L("sync.added.excludedApps", excludedMerge.addedCount)) }
            if gameMerge.addedCount > 0 { parts.append(L("sync.added.games", gameMerge.addedCount)) }
            if macroAdded > 0 { parts.append(L("sync.added.macros", macroAdded)) }
            if keyboardsUpdated > 0 { parts.append(L("sync.added.keyboards", keyboardsUpdated)) }

            communitySyncStatus = parts.isEmpty
                ? L("sync.upToDate")
                : L("sync.synced", parts.joined(separator: ", "))
        } catch {
            communitySyncStatus = L("sync.failed", error.localizedDescription)
        }
    }

    private func fetchData(from url: URL) async throws -> Data {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 10)
        request.setValue("MacPowerToys", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw URLError(.badServerResponse)
        }
        return data
    }

    func importMacrosFromFile() {
        guard let data = openJSONData() else { return }
        if let decoded = try? CommunitySync.decodeMacros(from: data) {
            let merge = CommunitySync.mergeMacros(existing: macros, incoming: decoded)
            macros = merge.merged
            communitySyncStatus = merge.addedCount > 0
                ? L("import.macros.added", merge.addedCount)
                : L("import.macros.none")
        } else {
            communitySyncStatus = L("import.macros.invalid")
        }
    }

    func exportMacrosToFile() {
        guard let data = try? CommunitySync.encodePrettyJSON(macros) else { return }
        saveJSONData(data, defaultFileName: "macpowertoys-macros.json")
    }

    func importAppsFromFile(kind: AppListKind) {
        guard let data = openJSONData() else { return }
        guard let decoded = try? CommunitySync.decodeApps(from: data) else {
            communitySyncStatus = L("import.apps.invalid")
            return
        }
        switch kind {
        case .excluded:
            let merge = CommunitySync.mergeApps(existing: excludedApps, incoming: decoded, dismissedIDs: [])
            excludedApps = merge.merged
            communitySyncStatus = L("import.apps.excludedAdded", merge.addedCount)
        case .game:
            let merge = CommunitySync.mergeApps(existing: gameApps, incoming: decoded, dismissedIDs: [])
            gameApps = merge.merged
            communitySyncStatus = L("import.apps.gameAdded", merge.addedCount)
        }
    }

    func exportAppsToFile(kind: AppListKind) {
        let items = (kind == .excluded) ? excludedApps : gameApps
        let fileName = (kind == .excluded) ? "macpowertoys-excluded-apps.json" : "macpowertoys-game-apps.json"
        guard let data = try? CommunitySync.encodePrettyJSON(items) else { return }
        saveJSONData(data, defaultFileName: fileName)
    }

    private func openJSONData() -> Data? {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return nil }
        return try? Data(contentsOf: url)
    }

    private func saveJSONData(_ data: Data, defaultFileName: String) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = defaultFileName
        guard panel.runModal() == .OK, let url = panel.url else { return }
        try? data.write(to: url, options: .atomic)
    }

    private func registerDarwinObserver() {
        guard !darwinObserverRegistered else { return }
        darwinObserverRegistered = true

        let center = CFNotificationCenterGetDarwinNotifyCenter()
        let observer = Unmanaged.passUnretained(self).toOpaque()
        CFNotificationCenterAddObserver(
            center,
            observer,
            { _, observer, _, _, _ in
                guard let observer else { return }
                let state = Unmanaged<AppState>.fromOpaque(observer).takeUnretainedValue()
                Task { @MainActor in
                    state.reloadFromSharedSettings()
                }
            },
            SharedSettingsStore.darwinNotificationName as CFString,
            nil,
            .deliverImmediately
        )
    }
}
