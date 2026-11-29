import AppKit
import Combine
import Foundation
import PowerToysCore
import UniformTypeIdentifiers
import WidgetKit

@MainActor
final class AppState: ObservableObject {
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

    @Published var hasAccessibilityPermission: Bool = false
    @Published var connectedExternalMice: [ConnectedMouseDevice] = []
    @Published var isSyncingCommunity: Bool = false
    @Published var communitySyncStatus: String = ""

    private let settings = SharedSettingsStore.shared
    private let hookManager = InputHookManager()
    private let hidMonitor = HIDDeviceMonitor()
    private var darwinObserverRegistered = false
    private var isReloading = false
    private var permissionTimer: Timer?

    init() {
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
        refreshAccessibilityAndHook()
        startHIDMonitoring()
        registerDarwinObserver()
        scheduleAutoSyncIfNeeded()
    }

    private func startHIDMonitoring() {
        hidMonitor.onDevicesChanged = { [weak self] devices in
            self?.connectedExternalMice = devices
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
        hookManager.syncFromSettings()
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

            settings.lastCommunitySyncDate = Date()

            var parts: [String] = []
            if excludedMerge.addedCount > 0 { parts.append("+\(excludedMerge.addedCount) app loại trừ") }
            if gameMerge.addedCount > 0 { parts.append("+\(gameMerge.addedCount) game") }
            if macroAdded > 0 { parts.append("+\(macroAdded) gõ tắt") }

            communitySyncStatus = parts.isEmpty
                ? "Đã cập nhật mới nhất từ GitHub"
                : "Đã đồng bộ: \(parts.joined(separator: ", "))"
        } catch {
            communitySyncStatus = "Không thể đồng bộ: \(error.localizedDescription)"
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
                ? "Đã nhập +\(merge.addedCount) từ gõ tắt"
                : "Không có từ gõ tắt mới để nhập"
        } else {
            communitySyncStatus = "File JSON gõ tắt không hợp lệ"
        }
    }

    func exportMacrosToFile() {
        guard let data = try? CommunitySync.encodePrettyJSON(macros) else { return }
        saveJSONData(data, defaultFileName: "macpowertoys-macros.json")
    }

    func importAppsFromFile(kind: AppListKind) {
        guard let data = openJSONData() else { return }
        guard let decoded = try? CommunitySync.decodeApps(from: data) else {
            communitySyncStatus = "File JSON danh sách app không hợp lệ"
            return
        }
        switch kind {
        case .excluded:
            let merge = CommunitySync.mergeApps(existing: excludedApps, incoming: decoded, dismissedIDs: [])
            excludedApps = merge.merged
            communitySyncStatus = "Đã nhập +\(merge.addedCount) app loại trừ"
        case .game:
            let merge = CommunitySync.mergeApps(existing: gameApps, incoming: decoded, dismissedIDs: [])
            gameApps = merge.merged
            communitySyncStatus = "Đã nhập +\(merge.addedCount) game"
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
