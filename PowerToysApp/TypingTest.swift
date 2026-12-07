import AppKit
import PowerToysCore
import SwiftUI

/// "Test Vietnamese Typing": a window with a box to type a sample into, which
/// watches what the event tap does meanwhile and says in plain words what is
/// wrong, so a user can find out on their own Mac without the Terminal.
struct TypingTestView: View {
    @ObservedObject var appState: AppState
    @ObservedObject private var recorder = DiagnosticsRecorder.shared
    @State private var text = ""
    @State private var phase = Phase.recording
    @FocusState private var isFocused: Bool
    /// Permission and the event tap are not published: look again every second.
    @State private var tick = 0
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    private var settings: SharedSettingsStore { .shared }

    var body: some View {
        let _ = tick // re-read the unpublished state each second
        VStack(alignment: .leading, spacing: 14) {
            statusBar
            Text(L("typingTest.instruction"))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Text(sample.keys)
                    .font(.system(.title3, design: .monospaced).weight(.semibold))
                    .textSelection(.enabled)
                Text("→ \(sample.expected)")
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }

            TextField(L("typingTest.placeholder"), text: $text)
                .textFieldStyle(.roundedBorder)
                .font(.title3)
                .focused($isFocused)
                .disabled(phase != .recording)

            VStack(alignment: .leading, spacing: 6) {
                checkRow(appState.hasAccessibilityPermission, L("typingTest.check.permission"))
                checkRow(appState.isHookRunning && appState.isHookEnabled, L("typingTest.check.tap"))
                checkRow(recorder.sessionKeyCount > 0,
                         L("typingTest.check.keys", recorder.sessionKeyCount))
                checkRow(transformedCount > 0, L("typingTest.check.transformed", transformedCount))
            }
            .font(.callout)

            verdictView

            HStack {
                Spacer()
                switch phase {
                case .recording:
                    Button(L("typingTest.stopAndCopy")) { stopAndCopy() }
                        .keyboardShortcut(.defaultAction)
                        .controlSize(.large)
                case .stopped:
                    Button(L("typingTest.recordAgain")) { restart() }
                        .controlSize(.large)
                }
            }
        }
        .padding(20)
        .frame(width: 460)
        .onAppear { restart() }
        .onDisappear { recorder.stopSession() }
        .onReceive(timer) { _ in
            appState.refreshAccessibilityAndHook()
            tick &+= 1
        }
    }

    private var transformedCount: Int { recorder.sessionCounts[.transformed] ?? 0 }

    private enum Phase { case recording, stopped }

    /// Says plainly whether keys are being recorded right now.
    @ViewBuilder
    private var statusBar: some View {
        switch phase {
        case .recording:
            HStack(spacing: 8) {
                Circle().fill(.red).frame(width: 10, height: 10)
                Text(L("typingTest.recording")).font(.headline)
            }
        case .stopped:
            Label(L("typingTest.stoppedCopied"), systemImage: "doc.on.clipboard.fill")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func stopAndCopy() {
        appState.copyDiagnosticReport()
        recorder.stopSession()
        phase = .stopped
    }

    private func restart() {
        text = ""
        phase = .recording
        recorder.startSession()
        appState.refreshAccessibilityAndHook()
        isFocused = true
    }

    private func checkRow(_ ok: Bool, _ title: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: ok ? "checkmark.circle.fill" : "circle.dashed")
                .foregroundStyle(ok ? .green : .secondary)
            Text(title)
        }
    }

    // MARK: Sample

    private var sample: (keys: String, expected: String) {
        switch settings.inputMethod {
        case .vni: return ("tie61ng vie65t", "tiếng việt")
        case .viqr: return ("tie^'ng vie^.t", "tiếng việt")
        default: return ("tieesng vieejt", "tiếng việt")
        }
    }

    // MARK: Verdict

    private enum Verdict {
        case waiting
        case working
        case problem(String, action: (title: String, run: () -> Void)?)
    }

    @ViewBuilder
    private var verdictView: some View {
        switch verdict {
        case .waiting:
            Label(L("typingTest.verdict.waiting"), systemImage: "keyboard")
                .foregroundStyle(.secondary)
        case .working:
            Label(L("typingTest.verdict.working"), systemImage: "checkmark.seal.fill")
                .foregroundStyle(.green)
        case let .problem(message, action):
            VStack(alignment: .leading, spacing: 8) {
                Label {
                    Text(message).fixedSize(horizontal: false, vertical: true)
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
                if let action {
                    Button(action.title, action: action.run)
                }
            }
        }
    }

    private var verdict: Verdict {
        let typed = text.precomposedStringWithCanonicalMapping.lowercased()
        if typed.contains(sample.expected) || (settings.characterEncoding != .unicode && transformedCount > 0) {
            return .working
        }

        // Problems that show before anything is typed.
        if !appState.hasAccessibilityPermission {
            return .problem(L("typingTest.problem.permission"),
                            action: (L("typingTest.action.openAccessibility"), openAccessibilitySettings))
        }
        if SystemProbe.isTranslocated {
            return .problem(L("typingTest.problem.translocated"), action: nil)
        }
        if appState.isInputSuspended {
            return .problem(L("typingTest.problem.devBuild"), action: nil)
        }
        if !appState.isHookRunning {
            return .problem(L("typingTest.problem.tapFailed"),
                            action: (L("typingTest.action.openAccessibility"), openAccessibilitySettings))
        }
        if !appState.isHookEnabled {
            return .problem(L("typingTest.problem.tapDisabled"), action: nil)
        }
        if let holder = SystemProbe.secureInputHolder() {
            return .problem(L("typingTest.problem.secureInput", holder), action: nil)
        }
        if !settings.isVietnameseEnabled {
            return .problem(L("typingTest.problem.vietnameseOff"),
                            action: (L("typingTest.action.turnOn"), { appState.isVietnameseEnabled = true }))
        }
        let others = SystemProbe.otherVietnameseInputApps()
        if !others.isEmpty {
            return .problem(L("typingTest.problem.otherIME", others.joined(separator: ", ")), action: nil)
        }
        let source = SystemProbe.currentInputSource()
        if source.localizedCaseInsensitiveContains("vietnam") || source.hasSuffix(".vi") {
            return .problem(L("typingTest.problem.inputSource", source), action: nil)
        }

        // Problems that show once keys are typed.
        guard !text.isEmpty else { return .waiting }
        if recorder.sessionKeyCount == 0 {
            return .problem(L("typingTest.problem.noKeys"),
                            action: (L("typingTest.action.openAccessibility"), openAccessibilitySettings))
        }
        if typed.count < sample.keys.count - 2 { return .waiting }
        return .problem(L("typingTest.problem.notTransformed", settings.inputMethod.rawValue.uppercased()), action: nil)
    }

    private func openAccessibilitySettings() {
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }
}
