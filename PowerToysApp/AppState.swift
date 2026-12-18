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
    @Published var appTheme: AppTheme {
        didSet {
            guard !isReloading else { return }
            settings.appTheme = appTheme
            applyAppTheme()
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

    // Keep Awake
    @Published var keepAwakeEnabled: Bool {
        didSet {
            guard !isReloading else { return }
            settings.keepAwakeEnabled = keepAwakeEnabled
            keepAwakeUntil = settings.keepAwakeUntil
            applyKeepAwake()
            ControlCenter.shared.reloadAllControls()
        }
    }
    @Published var keepAwakeDisplayOn: Bool {
        didSet {
            guard !isReloading else { return }
            settings.keepAwakeDisplayOn = keepAwakeDisplayOn
            applyKeepAwake()
        }
    }
    @Published var keepAwakeDuration: KeepAwakeDuration {
        didSet {
            guard !isReloading else { return }
            settings.keepAwakeDuration = keepAwakeDuration
            keepAwakeUntil = settings.keepAwakeUntil
            applyKeepAwake()
        }
    }
    /// End of the current Keep Awake period; nil while off or indefinite.
    @Published private(set) var keepAwakeUntil: Date?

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
            updateHookSideButtonAvailability()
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
    /// The release, while "Mac PowerToys Dev" handles keyboard and mouse (AppState+DevBuild).
    @Published var isPausedForDevBuild = false
    /// The development build: whether it handles keyboard and mouse, or leaves them to the release.
    @Published var devHandlesInput = UserDefaults.standard.object(forKey: AppState.devHandlesInputKey) as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(devHandlesInput, forKey: Self.devHandlesInputKey)
            devInputOwnershipChanged()
        }
    }
    var devBuildObservers: [NSObjectProtocol] = []
    @Published var connectedExternalMice: [ConnectedMouseDevice] = []
    /// Mice (`deviceKey`) that were seen sending a side button although their HID report
    /// descriptor declares none, i.e. the buttons arrive through a vendor driver or a
    /// virtual device. Learned from the event tap, kept across launches.
    @Published private(set) var learnedSideButtonMice: Set<String> =
        Set(UserDefaults.standard.stringArray(forKey: AppState.learnedSideButtonMiceKey) ?? [])

    /// Whether to offer the side-button mapping: a connected mouse declares a 4th/5th
    /// button, or was seen sending one. Stays true while the feature is on, so a mouse
    /// whose report descriptor under-reports never hides a toggle already in use.
    var mouseSupportsSideButtons: Bool {
        mouseButtonBackForward || connectedExternalMice.contains { hasSideButtons($0) }
    }

    private func hasSideButtons(_ mouse: ConnectedMouseDevice) -> Bool {
        mouse.hasSideButtons || learnedSideButtonMice.contains(mouse.deviceKey)
    }

    /// A side button was pressed, so every connected mouse that declares none is a
    /// candidate. The event carries no device identity, so with two such mice connected
    /// both are marked; the cost is one toggle offered to a mouse that cannot use it.
    private func noteSideButtonPressed() {
        let candidates = connectedExternalMice.filter { !hasSideButtons($0) }.map(\.deviceKey)
        guard !candidates.isEmpty else { return }
        let learned = learnedSideButtonMice.union(candidates)
        guard learned != learnedSideButtonMice else { return }
        learnedSideButtonMice = learned
        UserDefaults.standard.set(Array(learned), forKey: Self.learnedSideButtonMiceKey)
        updateHookSideButtonAvailability()
    }

    private func updateHookSideButtonAvailability() {
        hookManager.sideButtonsAvailable = mouseSupportsSideButtons
    }
    /// Combined result of "Sync Now" (General tab).
    @Published var communitySyncStatus: String = ""
    @Published var isSyncingAll = false
    /// Lists currently being synced and the latest result for each, shown under that list only.
    @Published var syncingLists: Set<CommunityList> = []
    @Published var syncStatus: [CommunityList: String] = [:]
    /// Provenance: which items were added by GitHub sync, by the last sync, or removed by the user.
    @Published private(set) var syncedIDs: [CommunityList: Set<String>] = [:]
    @Published private(set) var lastSyncAddedIDs: [CommunityList: Set<String>] = [:]
    @Published private(set) var dismissedIDs: [CommunityList: Set<String>] = [:]

    private static let learnedSideButtonMiceKey = "learnedSideButtonMice"

    private let settings = SharedSettingsStore.shared
    private let hookManager = InputHookManager()
    private let hidMonitor = HIDDeviceMonitor()
    private let keyboardRemapper = KeyboardRemapManager()
    private let keepAwakeManager = KeepAwakeManager()
    private var terminateObserver: NSObjectProtocol?
    private var darwinObserverRegistered = false
    private var isReloading = false
    private var permissionTimer: Timer?

    init() {
        self.appLanguage = settings.appLanguage
        self.appTheme = settings.appTheme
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
        self.keepAwakeEnabled = settings.keepAwakeEnabled
        self.keepAwakeDisplayOn = settings.keepAwakeDisplayOn
        self.keepAwakeDuration = settings.keepAwakeDuration
        self.keepAwakeUntil = settings.keepAwakeUntil
        self.reverseMouseScroll = settings.reverseMouseScroll
        self.smoothScrollingEnabled = settings.smoothScrollingEnabled
        self.mouseScrollSpeed = settings.mouseScrollSpeed
        self.mouseButtonBackForward = settings.mouseButtonBackForward
        self.autoSyncCommunityEnabled = settings.autoSyncCommunityEnabled
        self.keyboardRemapEnabled = settings.keyboardRemapEnabled
        self.keyboardProfiles = settings.keyboardProfiles
        self.knownKeyboardNames = settings.knownKeyboardNames
        setUpKeepAwake()
        applyAppTheme()
        loadSyncProvenance()
        refreshAccessibilityAndHook()
        setUpKeyboardRemap()
        startHIDMonitoring()
        registerDarwinObserver()
        scheduleAutoSyncIfNeeded()
        setUpDevBuildCoordination()
    }

    private func startHIDMonitoring() {
        hidMonitor.onDevicesChanged = { [weak self] devices in
            guard let self else { return }
            self.connectedExternalMice = devices
            self.updateHookSideButtonAvailability()
        }
        hidMonitor.onKeyboardsChanged = { [weak self] keyboards in
            guard let self else { return }
            self.connectedExternalKeyboards = keyboards
            self.applyKeyboardRemap()
        }
        hidMonitor.start()
        hookManager.onSideButtonPressed = { [weak self] in
            self?.noteSideButtonPressed()
        }
        updateHookSideButtonAvailability()
    }

    func refreshAccessibilityAndHook(prompt: Bool = false) {
        let trusted = InputHookManager.hasAccessibilityPermission(prompt: prompt)
        let permissionChanged = trusted != hasAccessibilityPermission
        hasAccessibilityPermission = trusted
        // The development build takes input over only with Accessibility (AppState+DevBuild).
        if permissionChanged { announceDevInput() }
        if trusted {
            permissionTimer?.invalidate()
            permissionTimer = nil
            // Left to the other build while it handles keyboard and mouse (AppState+DevBuild).
            if isInputSuspended {
                hookManager.stop()
            } else {
                _ = hookManager.start()
            }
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
        appTheme = settings.appTheme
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
        keepAwakeEnabled = settings.keepAwakeEnabled
        keepAwakeDisplayOn = settings.keepAwakeDisplayOn
        keepAwakeDuration = settings.keepAwakeDuration
        keepAwakeUntil = settings.keepAwakeUntil
        reverseMouseScroll = settings.reverseMouseScroll
        smoothScrollingEnabled = settings.smoothScrollingEnabled
        mouseScrollSpeed = settings.mouseScrollSpeed
        mouseButtonBackForward = settings.mouseButtonBackForward
        autoSyncCommunityEnabled = settings.autoSyncCommunityEnabled
        keyboardRemapEnabled = settings.keyboardRemapEnabled
        keyboardProfiles = settings.keyboardProfiles
        knownKeyboardNames = settings.knownKeyboardNames
        refreshSyncProvenance()
        hookManager.syncFromSettings()
        updateHookSideButtonAvailability()
        applyKeyboardRemap()
        applyKeepAwake()
        applyAppTheme()
    }

    // MARK: - Theme

    /// Sets the appearance of every window the app draws, the menu bar popover included.
    private func applyAppTheme() {
        switch appTheme {
        case .system: NSApp?.appearance = nil
        case .light: NSApp?.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp?.appearance = NSAppearance(named: .darkAqua)
        }
    }

    // MARK: - Keep Awake

    private func setUpKeepAwake() {
        keepAwakeManager.onExpired = { [weak self] in
            guard let self, self.keepAwakeEnabled else { return }
            self.keepAwakeEnabled = false
        }
        applyKeepAwake()
    }

    private func applyKeepAwake() {
        keepAwakeManager.apply(
            enabled: keepAwakeEnabled,
            keepDisplayOn: keepAwakeDisplayOn,
            until: keepAwakeUntil
        )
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
        guard AppEdition.supportsKeyboardRemap else { return }
        isKarabinerRunning = KeyboardRemapManager.isKarabinerRunning()
        Task.detached(priority: .utility) { [weak self] in
            let hasGlobal = KeyboardRemapManager.hasGlobalUserKeyMapping()
            await MainActor.run { self?.hasGlobalUserKeyMapping = hasGlobal }
        }
    }

    func applyKeyboardRemap() {
        // While a key is being captured for a keyboard, its mapping is lifted so the physical key
        // (not its remapped result) is what reaches the app.
        let profiles = keyboardProfiles.map { profile in
            var profile = profile
            if profile.deviceKey == keyCaptureDeviceKey { profile.isEnabled = false }
            return profile
        }
        let plan = KeyboardRemapPlanner.plan(
            enabled: keyboardRemapEnabled && AppEdition.supportsKeyboardRemap && !isInputSuspended,
            profiles: profiles
        )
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

        var list: CommunityList { self == .excluded ? .excludedApps : .gameApps }
    }

    /// One row in the "Manage Synced Items" sheet.
    struct SyncedItem: Identifiable, Hashable {
        let id: String
        let title: String
        let subtitle: String
        let isFromLastSync: Bool
    }

    // Provenance helpers: which items came from GitHub sync (vs. added by the user or defaults).

    func isSynced(_ id: String, in list: CommunityList) -> Bool {
        syncedIDs[list, default: []].contains(id)
    }

    private func currentIDs(of list: CommunityList) -> Set<String> {
        switch list {
        case .excludedApps: return Set(excludedApps.map(\.id))
        case .gameApps: return Set(gameApps.map(\.id))
        case .macros: return Set(macros.map(\.trigger))
        case .keyboards: return Set(knownKeyboardNames.keys)
        }
    }

    private func setSyncedIDs(_ ids: Set<String>, for list: CommunityList) {
        // Only keep IDs that are still in the list.
        let kept = ids.intersection(currentIDs(of: list))
        syncedIDs[list] = kept
        settings.setSyncedIDs(kept, for: list)
    }

    private func setLastSyncAddedIDs(_ ids: Set<String>, for list: CommunityList) {
        lastSyncAddedIDs[list] = ids
        settings.setLastSyncAddedIDs(ids, for: list)
    }

    private func dismiss(_ ids: Set<String>, in list: CommunityList) {
        guard !ids.isEmpty else { return }
        settings.setDismissedIDs(settings.dismissedIDs(for: list).union(ids), for: list)
        dismissedIDs[list] = settings.dismissedIDs(for: list)
    }

    private func undismiss(_ ids: Set<String>, in list: CommunityList) {
        settings.setDismissedIDs(settings.dismissedIDs(for: list).subtracting(ids), for: list)
        dismissedIDs[list] = settings.dismissedIDs(for: list)
    }

    /// Marks items as the user's own: they lose the GitHub tag and are never touched by undo/remove-synced.
    private func claimAsUserItems(_ ids: Set<String>, in list: CommunityList) {
        setSyncedIDs(syncedIDs[list, default: []].subtracting(ids), for: list)
        setLastSyncAddedIDs(lastSyncAddedIDs[list, default: []].subtracting(ids), for: list)
        undismiss(ids, in: list)
    }

    private func loadSyncProvenance() {
        // Older versions stored the whole bundled catalog as "synced"; keep only real overrides.
        let pruned = CommunitySync.pruneKnownKeyboards(knownKeyboardNames, builtIn: KnownKeyboardCatalog.defaultNamesByKey)
        if pruned.count != knownKeyboardNames.count {
            knownKeyboardNames = pruned
        }
        refreshSyncProvenance()
    }

    private func refreshSyncProvenance() {
        for list in CommunityList.allCases {
            // Every entry in the synced keyboard catalog came from GitHub (user aliases live in profiles).
            syncedIDs[list] = list == .keyboards
                ? currentIDs(of: list)
                : settings.syncedIDs(for: list).intersection(currentIDs(of: list))
            lastSyncAddedIDs[list] = settings.lastSyncAddedIDs(for: list)
            dismissedIDs[list] = settings.dismissedIDs(for: list)
        }
    }

    // App lists

    func addApp(id: String, name: String, kind: AppListKind) {
        let trimmedID = id.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedID.isEmpty else { return }
        let entry = ExcludedApp(id: trimmedID, name: trimmedName.isEmpty ? trimmedID : trimmedName)

        switch kind {
        case .excluded:
            guard !excludedApps.contains(where: { $0.id == trimmedID }) else { return }
            excludedApps.append(entry)
        case .game:
            guard !gameApps.contains(where: { $0.id == trimmedID }) else { return }
            gameApps.append(entry)
        }
        claimAsUserItems([trimmedID], in: kind.list)
    }

    func setApp(id: String, enabled: Bool, kind: AppListKind) {
        switch kind {
        case .excluded:
            guard let index = excludedApps.firstIndex(where: { $0.id == id }) else { return }
            excludedApps[index].isEnabled = enabled
        case .game:
            guard let index = gameApps.firstIndex(where: { $0.id == id }) else { return }
            gameApps[index].isEnabled = enabled
        }
    }

    func removeApp(id: String, kind: AppListKind) {
        removeApps([id], kind: kind)
    }

    private func removeApps(_ ids: Set<String>, kind: AppListKind) {
        switch kind {
        case .excluded: excludedApps.removeAll { ids.contains($0.id) }
        case .game: gameApps.removeAll { ids.contains($0.id) }
        }
        // Removed items stay removed: a later sync won't bring them back.
        dismiss(ids, in: kind.list)
        setSyncedIDs(syncedIDs[kind.list, default: []], for: kind.list)
    }

    func restoreDefaultApps(kind: AppListKind) {
        switch kind {
        case .excluded: excludedApps = SharedSettingsStore.defaultExcludedApps
        case .game: gameApps = SharedSettingsStore.defaultGameApps
        }
        setSyncedIDs([], for: kind.list)
        setLastSyncAddedIDs([], for: kind.list)
        syncStatus[kind.list] = nil
    }

    // Macros

    func addMacro(trigger: String, replacement: String) {
        macros.removeAll { $0.trigger == trigger }
        macros.append(MacroEntry(trigger: trigger, replacement: replacement))
        claimAsUserItems([trigger], in: .macros)
    }

    func removeMacro(_ macro: MacroEntry) {
        removeMacros(triggers: [macro.trigger])
    }

    private func removeMacros(triggers: Set<String>) {
        let wasSynced = triggers.intersection(syncedIDs[.macros, default: []])
        macros.removeAll { triggers.contains($0.trigger) }
        // Only synced presets need remembering; user macros are never re-added by sync anyway.
        dismiss(wasSynced, in: .macros)
        setSyncedIDs(syncedIDs[.macros, default: []], for: .macros)
    }

    // Keyboard names

    func removeSyncedKeyboardNames(_ keys: Set<String>) {
        for key in keys { knownKeyboardNames.removeValue(forKey: key) }
        dismiss(keys, in: .keyboards)
        setSyncedIDs(syncedIDs[.keyboards, default: []], for: .keyboards)
    }

    // Manage synced items

    func syncedItems(in list: CommunityList) -> [SyncedItem] {
        let synced = syncedIDs[list, default: []]
        let recent = lastSyncAddedIDs[list, default: []]
        switch list {
        case .excludedApps, .gameApps:
            let apps = list == .excludedApps ? excludedApps : gameApps
            return apps.filter { synced.contains($0.id) }.map {
                SyncedItem(id: $0.id, title: $0.name, subtitle: $0.id, isFromLastSync: recent.contains($0.id))
            }
        case .macros:
            return macros.filter { synced.contains($0.trigger) }.map {
                SyncedItem(id: $0.trigger, title: $0.trigger, subtitle: $0.replacement, isFromLastSync: recent.contains($0.trigger))
            }
        case .keyboards:
            return knownKeyboardNames.sorted { $0.value.localizedStandardCompare($1.value) == .orderedAscending }.map { entry in
                let subtitle = KnownKeyboardCatalog.defaultNamesByKey[entry.key]
                    .map { "\(entry.key) · \(L("settings.sync.builtInName", $0))" } ?? entry.key
                return SyncedItem(id: entry.key, title: entry.value, subtitle: subtitle, isFromLastSync: recent.contains(entry.key))
            }
        }
    }

    func hiddenItems(in list: CommunityList) -> [SyncedItem] {
        dismissedIDs[list, default: []].sorted().map {
            let title = (list == .keyboards ? KnownKeyboardCatalog.defaultNamesByKey[$0] : nil) ?? $0
            return SyncedItem(id: $0, title: title, subtitle: title == $0 ? "" : $0, isFromLastSync: false)
        }
    }

    func canUndoLastSync(_ list: CommunityList) -> Bool {
        if list == .keyboards { return settings.knownKeyboardNamesBeforeLastSync != nil }
        return !lastSyncAddedIDs[list, default: []].intersection(syncedIDs[list, default: []]).isEmpty
    }

    func removeSyncedItems(_ ids: Set<String>, in list: CommunityList) {
        let targets = ids.intersection(syncedIDs[list, default: []])
        guard !targets.isEmpty else { return }
        switch list {
        case .excludedApps: removeApps(targets, kind: .excluded)
        case .gameApps: removeApps(targets, kind: .game)
        case .macros: removeMacros(triggers: targets)
        case .keyboards: removeSyncedKeyboardNames(targets)
        }
        syncStatus[list] = L("sync.removed", targets.count)
    }

    func removeAllSyncedItems(in list: CommunityList) {
        removeSyncedItems(syncedIDs[list, default: []], in: list)
        setLastSyncAddedIDs([], for: list)
        if list == .keyboards { settings.knownKeyboardNamesBeforeLastSync = nil }
    }

    /// Puts the list back the way it was before the last sync. Items the user added are never touched.
    func undoLastSync(_ list: CommunityList) {
        if list == .keyboards {
            guard let previous = settings.knownKeyboardNamesBeforeLastSync else { return }
            knownKeyboardNames = previous
            settings.knownKeyboardNamesBeforeLastSync = nil
            setSyncedIDs(Set(previous.keys), for: .keyboards)
            setLastSyncAddedIDs([], for: .keyboards)
            syncStatus[list] = L("sync.undo.keyboards")
            return
        }
        let targets = lastSyncAddedIDs[list, default: []].intersection(syncedIDs[list, default: []])
        removeSyncedItems(targets, in: list)
        setLastSyncAddedIDs([], for: list)
        syncStatus[list] = L("sync.undo.done", targets.count)
    }

    /// Lets sync add a removed item again on the next sync.
    func allowAgain(_ ids: Set<String>, in list: CommunityList) {
        undismiss(ids, in: list)
    }

    // Sync

    private func scheduleAutoSyncIfNeeded() {
        guard autoSyncCommunityEnabled else { return }
        let lastSync = settings.lastCommunitySyncDate ?? .distantPast
        guard Date().timeIntervalSince(lastSync) >= 86_400 else { return }
        Task { @MainActor [weak self] in
            await self?.syncAll(includeMacroPresets: false)
        }
    }

    private enum SyncOutcome {
        case changed(String)
        case upToDate
        case failed(String)
    }

    /// Syncs a single list from GitHub and reports the result under that list only.
    func sync(_ list: CommunityList) async {
        guard !syncingLists.contains(list) else { return }
        syncingLists.insert(list)
        defer { syncingLists.remove(list) }

        switch await performSync(list) {
        case .changed(let detail): syncStatus[list] = detail
        case .upToDate: syncStatus[list] = L("sync.\(list.rawValue).upToDate")
        case .failed(let message): syncStatus[list] = L("sync.failed", message)
        }
    }

    /// Syncs every community list (General tab and the daily auto-sync).
    func syncAll(includeMacroPresets: Bool = false) async {
        guard !isSyncingAll else { return }
        isSyncingAll = true
        defer { isSyncingAll = false }

        var lists: [CommunityList] = [.excludedApps, .gameApps, .keyboards]
        if includeMacroPresets { lists.insert(.macros, at: 2) }

        var parts: [String] = []
        var anySucceeded = false
        for list in lists where !syncingLists.contains(list) {
            syncingLists.insert(list)
            let outcome = await performSync(list)
            syncingLists.remove(list)
            let name = L("sync.list.\(list.rawValue)")
            switch outcome {
            case .changed(let detail):
                syncStatus[list] = detail
                parts.append(L("sync.part.changed", name, shortChange(list)))
                anySucceeded = true
            case .upToDate:
                syncStatus[list] = L("sync.\(list.rawValue).upToDate")
                parts.append(L("sync.part.upToDate", name))
                anySucceeded = true
            case .failed(let message):
                syncStatus[list] = L("sync.failed", message)
                parts.append(L("sync.part.failed", name))
            }
        }
        if anySucceeded { settings.lastCommunitySyncDate = Date() }
        communitySyncStatus = parts.joined(separator: " · ")
    }

    /// Short "+N" / "+N, ~M" form of the last change, for the combined summary.
    private var lastChangeSummary: [CommunityList: String] = [:]
    private func shortChange(_ list: CommunityList) -> String { lastChangeSummary[list] ?? "" }

    private func performSync(_ list: CommunityList) async -> SyncOutcome {
        do {
            switch list {
            case .excludedApps, .gameApps:
                let kind: AppListKind = list == .excludedApps ? .excluded : .game
                let url = list == .excludedApps ? CommunitySync.excludedAppsURL : CommunitySync.gameAppsURL
                let remote = try CommunitySync.decodeApps(from: await fetchData(from: url))
                let existing = list == .excludedApps ? excludedApps : gameApps
                let merge = CommunitySync.mergeApps(existing: existing, incoming: remote, dismissedIDs: settings.dismissedIDs(for: list))
                guard merge.addedCount > 0 else { return .upToDate }
                switch kind {
                case .excluded: excludedApps = merge.merged
                case .game: gameApps = merge.merged
                }
                recordSyncAdded(Set(merge.addedIDs), in: list)
                lastChangeSummary[list] = "+\(merge.addedCount)"
                return .changed(L("sync.\(list.rawValue).added", merge.addedCount))

            case .macros:
                let remote = try CommunitySync.decodeMacros(from: await fetchData(from: CommunitySync.macroPresetsURL))
                let merge = CommunitySync.mergeMacros(existing: macros, incoming: remote, dismissedTriggers: settings.dismissedIDs(for: .macros))
                guard merge.addedCount > 0 else { return .upToDate }
                macros = merge.merged
                recordSyncAdded(Set(merge.addedTriggers), in: .macros)
                lastChangeSummary[list] = "+\(merge.addedCount)"
                return .changed(L("sync.macros.added", merge.addedCount))

            case .keyboards:
                let remote = try CommunitySync.decodeKnownKeyboards(from: await fetchData(from: CommunitySync.knownKeyboardsURL))
                let merge = CommunitySync.mergeKnownKeyboards(
                    existing: knownKeyboardNames,
                    incoming: remote,
                    builtIn: KnownKeyboardCatalog.defaultNamesByKey,
                    dismissedIDs: settings.dismissedIDs(for: .keyboards)
                )
                guard merge.merged != knownKeyboardNames else { return .upToDate }
                settings.knownKeyboardNamesBeforeLastSync = knownKeyboardNames
                knownKeyboardNames = merge.merged
                // Every synced keyboard name comes from GitHub; user aliases live in the keyboard profiles.
                setSyncedIDs(Set(merge.merged.keys), for: .keyboards)
                setLastSyncAddedIDs(Set(merge.addedIDs), for: .keyboards)
                lastChangeSummary[list] = "+\(merge.addedCount), ~\(merge.updatedCount)"
                return .changed(L("sync.keyboards.changed", merge.addedCount, merge.updatedCount))
            }
        } catch {
            return .failed(error.localizedDescription)
        }
    }

    private func recordSyncAdded(_ ids: Set<String>, in list: CommunityList) {
        setSyncedIDs(syncedIDs[list, default: []].union(ids), for: list)
        setLastSyncAddedIDs(ids, for: list)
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

    // Import / export (imported items count as the user's own)

    func importMacrosFromFile() {
        guard let data = openJSONData() else { return }
        if let decoded = try? CommunitySync.decodeMacros(from: data) {
            let merge = CommunitySync.mergeMacros(existing: macros, incoming: decoded)
            macros = merge.merged
            claimAsUserItems(Set(merge.addedTriggers), in: .macros)
            syncStatus[.macros] = merge.addedCount > 0
                ? L("import.macros.added", merge.addedCount)
                : L("import.macros.none")
        } else {
            syncStatus[.macros] = L("import.macros.invalid")
        }
    }

    func exportMacrosToFile() {
        guard let data = try? CommunitySync.encodePrettyJSON(macros) else { return }
        saveJSONData(data, defaultFileName: "macpowertoys-macros.json")
    }

    func importAppsFromFile(kind: AppListKind) {
        guard let data = openJSONData() else { return }
        guard let decoded = try? CommunitySync.decodeApps(from: data) else {
            syncStatus[kind.list] = L("import.apps.invalid")
            return
        }
        switch kind {
        case .excluded:
            let merge = CommunitySync.mergeApps(existing: excludedApps, incoming: decoded, dismissedIDs: [])
            excludedApps = merge.merged
            claimAsUserItems(Set(merge.addedIDs), in: .excludedApps)
            syncStatus[.excludedApps] = L("import.apps.excludedAdded", merge.addedCount)
        case .game:
            let merge = CommunitySync.mergeApps(existing: gameApps, incoming: decoded, dismissedIDs: [])
            gameApps = merge.merged
            claimAsUserItems(Set(merge.addedIDs), in: .gameApps)
            syncStatus[.gameApps] = L("import.apps.gameAdded", merge.addedCount)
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
