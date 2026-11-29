import AppKit
import Combine
import Foundation
import PowerToysCore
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

    @Published var hasAccessibilityPermission: Bool = false

    private let settings = SharedSettingsStore.shared
    private let hookManager = InputHookManager()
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
        refreshAccessibilityAndHook()
        registerDarwinObserver()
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
        hookManager.syncFromSettings()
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
