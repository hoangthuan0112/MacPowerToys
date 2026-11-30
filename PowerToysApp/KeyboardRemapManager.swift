import AppKit
import Foundation
import PowerToysCore

/// Applies per-device `UserKeyMapping` to external keyboards via `/usr/bin/hidutil`.
///
/// The mapping lives in the HID event system (below CGEventTap), so it needs no Input Monitoring
/// permission, works under Secure Input, and the Vietnamese IME simply sees the remapped key.
///
/// Caveats handled here:
/// - The mapping is attached to the device's current HID service, so it disappears when the keyboard
///   reconnects (unplug, Bluetooth sleep) or the Mac wakes: re-apply on every connect and on wake.
/// - If the app crashes the mapping stays: the device keys we pushed are persisted and cleaned up
///   on next launch.
@MainActor
final class KeyboardRemapManager {
    var onStatusChanged: ((String?) -> Void)?

    private let settings: SharedSettingsStore
    private let queue = DispatchQueue(label: "com.macpowertoys.keyboardRemap")
    nonisolated private static let hidutilPath = "/usr/bin/hidutil"

    /// JSON last pushed per device key during this run (nil entry = nothing pushed).
    private var pushed: [String: String] = [:]
    private var lastKeyboards: [ConnectedKeyboardDevice] = []
    private var lastProfiles: [KeyboardProfile] = []
    private var lastEnabled = false
    private var wakeObserver: NSObjectProtocol?

    init(settings: SharedSettingsStore = .shared) {
        self.settings = settings
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.reapplyAll()
            }
        }
    }

    /// Reconciles the system state with the desired profiles for the currently connected keyboards.
    func apply(enabled: Bool, profiles: [KeyboardProfile], keyboards: [ConnectedKeyboardDevice]) {
        // Keyboards that (re)appeared have a fresh HID service with no mapping.
        let previousKeys = Set(lastKeyboards.map(\.deviceKey))
        for keyboard in keyboards where !previousKeys.contains(keyboard.deviceKey) {
            pushed.removeValue(forKey: keyboard.deviceKey)
        }

        lastEnabled = enabled
        lastProfiles = profiles
        lastKeyboards = keyboards

        var applied = settings.appliedKeyboardRemapDeviceKeys
        let profilesByKey = Dictionary(profiles.map { ($0.deviceKey, $0) }, uniquingKeysWith: { _, last in last })

        for keyboard in keyboards {
            let key = keyboard.deviceKey
            let rules = profilesByKey[key].flatMap { $0.isEnabled ? $0.effectiveRules : nil } ?? []
            let desired: String? = (enabled && !rules.isEmpty) ? KeyboardRemapEncoder.userKeyMappingJSON(rules) : nil

            if let desired {
                guard pushed[key] != desired else { continue }
                pushed[key] = desired
                applied.insert(key)
                run(keyboard: keyboard, json: desired)
            } else if pushed[key] != nil || applied.contains(key) {
                // Clear what we pushed earlier in this run, or a leftover from a previous (crashed) run.
                pushed.removeValue(forKey: key)
                applied.remove(key)
                run(keyboard: keyboard, json: KeyboardRemapEncoder.userKeyMappingJSON([]))
            }
        }

        settings.appliedKeyboardRemapDeviceKeys = applied
    }

    /// Pushes every mapping again (after wake, or from the "Áp dụng lại" button).
    func reapplyAll() {
        pushed.removeAll()
        apply(enabled: lastEnabled, profiles: lastProfiles, keyboards: lastKeyboards)
    }

    /// Removes the mapping from one connected keyboard right away.
    func reset(keyboard: ConnectedKeyboardDevice) {
        pushed.removeValue(forKey: keyboard.deviceKey)
        var applied = settings.appliedKeyboardRemapDeviceKeys
        applied.remove(keyboard.deviceKey)
        settings.appliedKeyboardRemapDeviceKeys = applied
        run(keyboard: keyboard, json: KeyboardRemapEncoder.userKeyMappingJSON([]))
    }

    /// Clears every mapping we pushed. Blocks until done: meant for app termination.
    func clearAllSynchronously() {
        let applied = settings.appliedKeyboardRemapDeviceKeys
        let empty = KeyboardRemapEncoder.userKeyMappingJSON([])
        for keyboard in lastKeyboards where applied.contains(keyboard.deviceKey) {
            let matching = KeyboardRemapEncoder.matchingJSON(vendorID: keyboard.vendorID, productID: keyboard.productID)
            _ = queue.sync { Self.runHidutil(["property", "--matching", matching, "--set", empty]) }
        }
        pushed.removeAll()
        settings.appliedKeyboardRemapDeviceKeys = []
    }

    private func run(keyboard: ConnectedKeyboardDevice, json: String) {
        let matching = KeyboardRemapEncoder.matchingJSON(vendorID: keyboard.vendorID, productID: keyboard.productID)
        let name = keyboard.name
        queue.async { [weak self] in
            let result = Self.runHidutil(["property", "--matching", matching, "--set", json])
            let status: String? = result.success ? nil : L("keyboardRemap.applyFailed", name, result.output)
            DispatchQueue.main.async {
                MainActor.assumeIsolated {
                    self?.onStatusChanged?(status)
                }
            }
        }
    }

    // MARK: - Conflict detection

    /// True when a global (non device-specific) `UserKeyMapping` is set, e.g. by a LaunchAgent script.
    /// A per-device mapping replaces it on that keyboard, so the user should know.
    ///
    /// `--get` without matching lists every service (including the external keyboards we mapped),
    /// so only look at built-in keyboards: this app never touches them, so a mapping there comes
    /// from a global `hidutil property --set`.
    nonisolated static func hasGlobalUserKeyMapping() -> Bool {
        let matching = "{\"PrimaryUsagePage\":1,\"PrimaryUsage\":6,\"Built-In\":true}"
        let result = runHidutil(["property", "--matching", matching, "--get", "UserKeyMapping"])
        guard result.success else { return false }
        return result.output.contains("HIDKeyboardModifierMappingSrc")
    }

    /// Karabiner-Elements seizes keyboards through its virtual device, so mappings on the
    /// physical device have no effect while it runs.
    static func isKarabinerRunning() -> Bool {
        NSWorkspace.shared.runningApplications.contains {
            ($0.bundleIdentifier ?? "").hasPrefix("org.pqrs.")
        }
    }

    nonisolated private static func runHidutil(_ arguments: [String]) -> (success: Bool, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: hidutilPath)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do {
            try process.run()
        } catch {
            return (false, error.localizedDescription)
        }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        let output = String(decoding: data, as: UTF8.self)
        return (process.terminationStatus == 0, output)
    }
}
