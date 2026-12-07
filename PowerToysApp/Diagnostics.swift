import AppKit
import Carbon.HIToolbox
import OSLog
import PowerToysCore

/// What the app can say about why Vietnamese typing does or does not work on a Mac
/// it cannot be debugged on: the unified log, and a report the user copies from
/// Settings ("Copy Diagnostic Info") and sends back.
///
/// Never records what was typed: only why a key was left alone, and in which app.
///
///     log stream --level debug --predicate 'subsystem == "com.macpowertoys.app"'
enum Diagnostics {
    static let subsystem = Bundle.main.bundleIdentifier ?? "com.macpowertoys.app"
    static let hook = Logger(subsystem: subsystem, category: "hook")
    static let permission = Logger(subsystem: subsystem, category: "permission")
}

/// Why `InputHookManager.handleKeyDown` did what it did with one key.
enum KeyOutcome: String, CaseIterable {
    case transformed = "transformed"
    case passedThrough = "typed as is"
    case vietnameseOff = "Vietnamese off (E)"
    case secureInput = "Secure Input on"
    case secureTextField = "password field"
    case excludedApp = "excluded app"
    case integratedTerminal = "IDE terminal"
    case gameMode = "game mode"
    case modifier = "⌘/⌃/⌥ held"
    case noCharacter = "no character"
}

/// Recent key outcomes and hook events, kept in memory for the diagnostic report.
@MainActor
final class DiagnosticsRecorder: ObservableObject {
    static let shared = DiagnosticsRecorder()

    private(set) var counts: [KeyOutcome: Int] = [:]
    /// Keys since the typing test started (TypingTest.swift), shown as they come.
    @Published private(set) var sessionCounts: [KeyOutcome: Int] = [:]
    @Published private(set) var isSessionRunning = false
    private var recent: [String] = []
    private var lastKeyNote: String?
    private let maxRecent = 40
    private let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    /// One key. Repeats of the same outcome in the same app are counted, not listed.
    func startSession() {
        sessionCounts = [:]
        isSessionRunning = true
        note("typing test started")
    }

    func stopSession() {
        guard isSessionRunning else { return }
        isSessionRunning = false
        note("typing test ended")
    }

    var sessionKeyCount: Int { sessionCounts.values.reduce(0, +) }

    func key(_ outcome: KeyOutcome, app: String?) {
        counts[outcome, default: 0] += 1
        if isSessionRunning { sessionCounts[outcome, default: 0] += 1 }
        let note = "key: \(outcome.rawValue) in \(app ?? "?")"
        Diagnostics.hook.debug("\(note, privacy: .public)")
        guard note != lastKeyNote else { return }
        lastKeyNote = note
        append(note)
    }

    /// Anything else worth seeing in the report: permission, event tap, pauses.
    func note(_ text: String) {
        Diagnostics.hook.notice("\(text, privacy: .public)")
        lastKeyNote = nil
        append(text)
    }

    private func append(_ text: String) {
        recent.append("\(timeFormatter.string(from: Date())) \(text)")
        if recent.count > maxRecent { recent.removeFirst(recent.count - maxRecent) }
    }

    var recentLines: [String] { recent }
}

/// Facts about this Mac the report needs, read when the user asks for it.
enum SystemProbe {
    /// The process that has Secure Input on, which stops every key from being changed.
    static func secureInputHolder() -> String? {
        guard let session = CGSessionCopyCurrentDictionary() as? [String: Any],
              let pid = session["kCGSSessionSecureInputPID"] as? Int, pid > 0 else {
            return IsSecureEventInputEnabled() ? "on (owner unknown)" : nil
        }
        let name = NSRunningApplication(processIdentifier: pid_t(pid))?.localizedName ?? "?"
        return "\(name) (pid \(pid))"
    }

    /// Other Vietnamese input apps, which fight over the same keys.
    static func otherVietnameseInputApps() -> [String] {
        let markers = ["evkey", "openkey", "gotiengviet", "unikey", "vietkey", "xkey"]
        return NSWorkspace.shared.runningApplications.compactMap { app in
            let id = (app.bundleIdentifier ?? "").lowercased()
            let name = (app.localizedName ?? "").lowercased()
            guard markers.contains(where: { id.contains($0) || name.contains($0) }) else { return nil }
            return "\(app.localizedName ?? "?") (\(app.bundleIdentifier ?? "?"))"
        }
    }

    /// The macOS keyboard input source, which should be ABC or U.S.
    static func currentInputSource() -> String {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
              let pointer = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else { return "?" }
        return Unmanaged<CFString>.fromOpaque(pointer).takeUnretainedValue() as String
    }

    static var isTranslocated: Bool { Bundle.main.bundlePath.contains("/AppTranslocation/") }
}

extension AppState {
    /// The text "Copy Diagnostic Info" puts on the clipboard.
    func diagnosticReport() -> String {
        let info = Bundle.main.infoDictionary ?? [:]
        let version = info["CFBundleShortVersionString"] as? String ?? "?"
        let build = info["CFBundleVersion"] as? String ?? "?"
        let settings = SharedSettingsStore.shared
        let excluded = settings.excludedApps.map(\.id)
        let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "?"
        let recorder = DiagnosticsRecorder.shared
        let otherIMEs = SystemProbe.otherVietnameseInputApps()

        var lines: [String] = []
        lines.append("Mac PowerToys \(version) (\(build)) \(Bundle.main.bundleIdentifier ?? "?")")
        lines.append("macOS \(ProcessInfo.processInfo.operatingSystemVersionString)")
        lines.append("App path: \(Bundle.main.bundlePath)\(SystemProbe.isTranslocated ? "  ← TRANSLOCATED: move the app to /Applications" : "")")
        lines.append("")
        lines.append("Accessibility (AXIsProcessTrusted): \(InputHookManager.hasAccessibilityPermission(prompt: false))")
        lines.append("Event tap: \(hookStatusDescription)")
        lines.append("Paused for the Dev build: \(isInputSuspended)")
        lines.append("Secure Input: \(SystemProbe.secureInputHolder() ?? "off")")
        lines.append("Other Vietnamese input apps: \(otherIMEs.isEmpty ? "none" : otherIMEs.joined(separator: ", "))")
        lines.append("macOS input source: \(SystemProbe.currentInputSource())")
        lines.append("Frontmost app: \(front)\(excluded.contains(front) ? "  ← EXCLUDED" : "")")
        lines.append("")
        lines.append("Vietnamese on: \(settings.isVietnameseEnabled)")
        lines.append("Input method: \(settings.inputMethod.rawValue), encoding: \(settings.characterEncoding.rawValue)")
        lines.append("Game mode: \(settings.gameModeEnabled), exclude IDE terminals: \(settings.excludeIntegratedTerminals)")
        lines.append("Excluded apps (\(excluded.count)): \(excluded.joined(separator: ", "))")
        lines.append("")
        let counts = KeyOutcome.allCases.compactMap { outcome in
            recorder.counts[outcome].map { "\(outcome.rawValue) \($0)" }
        }
        lines.append("Keys since launch: \(counts.isEmpty ? "none seen" : counts.joined(separator: ", "))")
        let testCounts = KeyOutcome.allCases.compactMap { outcome in
            recorder.sessionCounts[outcome].map { "\(outcome.rawValue) \($0)" }
        }
        lines.append("Keys in the typing test: \(testCounts.isEmpty ? "none seen" : testCounts.joined(separator: ", "))")
        lines.append("Recent:")
        lines.append(contentsOf: recorder.recentLines.map { "  \($0)" })
        return lines.joined(separator: "\n")
    }

    func copyDiagnosticReport() {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(diagnosticReport(), forType: .string)
    }
}
