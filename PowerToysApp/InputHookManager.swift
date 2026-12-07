import AppKit
import ApplicationServices
import Carbon.HIToolbox
import Foundation
import PowerToysCore

/// Intercepts global keyboard and mouse events via a single CGEventTap:
/// 1. Vietnamese IME (Telex / VNI / Macro) via Backspace + Unicode synthesis
/// 2. Discrete external mouse scroll reversal & speed multiplier (Trackpad untouched)
/// 3. Side mouse buttons (3/4) mapped to Back / Forward (Cmd+[ / Cmd+])
/// 4. External keyboard "key → shortcut" rules: `hidutil` remaps the key to a slot key (F13-F20)
///    on that keyboard only, and the slot key is turned into the shortcut here.
@MainActor
final class InputHookManager {
    private static let syntheticEventMarker: Int64 = 0x4D50_5459 // "MPTY"

    private let engine = VietnameseEngine()
    private let settings: SharedSettingsStore
    private let smoothScroll = SmoothScrollAnimator(syntheticMarker: syntheticEventMarker)
    private var gameMode = GameModeState()
    private var eventTap: CFMachPort?
    private var runLoopSource: CFRunLoopSource?
    private var cachedTerminalCheckTime: CFAbsoluteTime = 0
    private var cachedTerminalPID: pid_t = 0
    private var cachedIsIntegratedTerminal: Bool = false
    private var enabledManualAXPids: Set<pid_t> = []
    private var cachedExcludedBundleIDs: Set<String> = []
    private var cachedGameBundleIDs: Set<String> = []
    private var spotlightGuardUntil: CFAbsoluteTime = 0
    private var spotlightCaretMoved = false
    /// Slot virtual key code → shortcut to post (see `KeyboardRemapPlanner`).
    var shortcutSlots: [UInt16: KeyShortcut] = [:]
    /// While set, the next non-modifier key press is handed here and swallowed. The tap sees it
    /// before system shortcuts (⇧⌘4, ⌘Space…), which an in-app NSEvent monitor never receives.
    var shortcutCaptureHandler: ((UInt16, UInt64) -> Void)?
    var isRunning: Bool { eventTap != nil }
    private var tapDisabledCount = 0

    var isTapEnabled: Bool { eventTap.map { CGEvent.tapIsEnabled(tap: $0) } ?? false }

    /// For the diagnostic report: whether the tap exists and macOS has it enabled.
    var statusDescription: String {
        guard let tap = eventTap else { return "not running" }
        let enabled = CGEvent.tapIsEnabled(tap: tap)
        return "running, \(enabled ? "enabled" : "DISABLED by macOS"), re-enabled \(tapDisabledCount)×"
    }

    init(settings: SharedSettingsStore = .shared) {
        self.settings = settings
        syncFromSettings()
    }

    func syncFromSettings() {
        engine.inputMethod = settings.inputMethod
        engine.characterEncoding = settings.characterEncoding
        engine.customMapping = settings.customKeyMapping
        engine.toneStyle = settings.toneStyle
        engine.macrosEnabled = settings.macrosEnabled
        engine.macros = settings.macros
        cachedExcludedBundleIDs = Set(settings.excludedApps.map(\.id))
        cachedGameBundleIDs = Set(settings.gameApps.map(\.id))
    }

    static func hasAccessibilityPermission(prompt: Bool = false) -> Bool {
        let key = "AXTrustedCheckOptionPrompt" as CFString
        let options = [key: prompt] as CFDictionary
        return AXIsProcessTrustedWithOptions(options)
    }

    @discardableResult
    func start() -> Bool {
        guard eventTap == nil else { return true }
        guard Self.hasAccessibilityPermission(prompt: false) else {
            DiagnosticsRecorder.shared.note("event tap not started: no Accessibility")
            return false
        }

        let mask: CGEventMask =
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.keyUp.rawValue) |
            (1 << CGEventType.leftMouseDown.rawValue) |
            (1 << CGEventType.rightMouseDown.rawValue) |
            (1 << CGEventType.otherMouseDown.rawValue) |
            (1 << CGEventType.otherMouseUp.rawValue) |
            (1 << CGEventType.scrollWheel.rawValue)

        let refcon = Unmanaged.passUnretained(self).toOpaque()
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .defaultTap,
            eventsOfInterest: mask,
            callback: { _, type, event, userInfo in
                guard let userInfo else { return Unmanaged.passUnretained(event) }
                let manager = Unmanaged<InputHookManager>.fromOpaque(userInfo).takeUnretainedValue()
                return manager.handleEvent(type: type, event: event)
            },
            userInfo: refcon
        ) else {
            DiagnosticsRecorder.shared.note("event tap FAILED: CGEvent.tapCreate returned nil with Accessibility granted")
            return false
        }

        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)

        self.eventTap = tap
        self.runLoopSource = source
        DiagnosticsRecorder.shared.note("event tap started, enabled: \(CGEvent.tapIsEnabled(tap: tap))")
        return true
    }

    func stop() {
        if let tap = eventTap {
            DiagnosticsRecorder.shared.note("event tap stopped")
            CGEvent.tapEnable(tap: tap, enable: false)
            // Without this the disabled tap stays registered, and start() adds
            // another: one more for each pause (AppState+DevBuild).
            CFMachPortInvalidate(tap)
        }
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        eventTap = nil
        runLoopSource = nil
        smoothScroll.stop()
        engine.reset()
    }

    private func handleEvent(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            tapDisabledCount += 1
            DiagnosticsRecorder.shared.note("event tap disabled by macOS (\(type == .tapDisabledByTimeout ? "timeout" : "user input")), re-enabling")
            if let tap = eventTap {
                CGEvent.tapEnable(tap: tap, enable: true)
            }
            return Unmanaged.passUnretained(event)
        }

        if event.getIntegerValueField(.eventSourceUserData) == Self.syntheticEventMarker {
            return Unmanaged.passUnretained(event)
        }

        if let capture = shortcutCaptureHandler, type == .keyDown || type == .keyUp {
            let code = UInt16(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode))
            if type == .keyDown, event.getIntegerValueField(.keyboardEventAutorepeat) == 0 {
                shortcutCaptureHandler = nil
                capture(code, event.flags.rawValue & KeyShortcut.allFlags)
            }
            return nil
        }

        if (type == .keyDown || type == .keyUp), !shortcutSlots.isEmpty,
           let shortcut = shortcutSlots[UInt16(truncatingIfNeeded: event.getIntegerValueField(.keyboardEventKeycode))] {
            postShortcut(shortcut, keyDown: type == .keyDown, like: event)
            return nil
        }

        // Mouse scroll wheel handling (external discrete mouse only)
        if type == .scrollWheel {
            return handleScrollEvent(event)
        }

        // Mouse side buttons (button 3 = Back, button 4 = Forward)
        if type == .otherMouseDown || type == .otherMouseUp {
            if type == .otherMouseDown {
                engine.reset()
            }
            return handleOtherMouse(type: type, event: event)
        }

        if type == .leftMouseDown || type == .rightMouseDown {
            engine.reset()
            noteSpotlightMouseDown()
            return Unmanaged.passUnretained(event)
        }

        guard type == .keyDown else {
            return Unmanaged.passUnretained(event)
        }

        noteSpotlightKeyDown(event)
        return handleKeyDown(event)
    }

    // MARK: - Mouse Handling

    private func handleScrollEvent(_ event: CGEvent) -> Unmanaged<CGEvent>? {
        let isContinuous = event.getIntegerValueField(.scrollWheelEventIsContinuous) != 0
        let deltaY = event.getIntegerValueField(.scrollWheelEventDeltaAxis1)
        let deltaX = event.getIntegerValueField(.scrollWheelEventDeltaAxis2)

        // Never alter Trackpad / Magic Mouse continuous gestures
        guard !isContinuous else {
            return Unmanaged.passUnretained(event)
        }

        if settings.smoothScrollingEnabled {
            smoothScroll.enqueue(
                deltaY: deltaY,
                deltaX: deltaX,
                reverseScroll: settings.reverseMouseScroll,
                speedMultiplier: settings.mouseScrollSpeed
            )
            return nil // Suppress discrete jump; animator emits smooth pixel steps
        }

        let transformed = MouseScrollHelper.transform(
            deltaY: deltaY,
            deltaX: deltaX,
            isContinuous: isContinuous,
            reverseScroll: settings.reverseMouseScroll,
            speedMultiplier: settings.mouseScrollSpeed
        )

        if transformed.shouldModify {
            event.setIntegerValueField(.scrollWheelEventDeltaAxis1, value: transformed.deltaY)
            event.setIntegerValueField(.scrollWheelEventDeltaAxis2, value: transformed.deltaX)
        }

        return Unmanaged.passUnretained(event)
    }

    private func handleOtherMouse(type: CGEventType, event: CGEvent) -> Unmanaged<CGEvent>? {
        let buttonNumber = event.getIntegerValueField(.mouseEventButtonNumber)
        guard buttonNumber == 3 || buttonNumber == 4 else {
            return Unmanaged.passUnretained(event)
        }

        // When disabled, suppress side buttons completely so browsers/apps don't navigate
        guard settings.mouseButtonBackForward else {
            return nil
        }

        if type == .otherMouseDown {
            sendCommandBracket(keyCode: buttonNumber == 3 ? 33 : 30) // '[' or ']'
        }
        return nil
    }

    private func sendCommandBracket(keyCode: CGKeyCode) {
        let source = CGEventSource(stateID: .hidSystemState)
        if let down = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: true),
           let up = CGEvent(keyboardEventSource: source, virtualKey: keyCode, keyDown: false) {
            down.flags = .maskCommand
            up.flags = .maskCommand
            down.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventMarker)
            up.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventMarker)
            down.post(tap: .cgSessionEventTap)
            up.post(tap: .cgSessionEventTap)
        }
    }

    // MARK: - Keyboard Handling

    /// Posts the shortcut instead of the slot key. Key repeat follows the physical key.
    private func postShortcut(_ shortcut: KeyShortcut, keyDown: Bool, like original: CGEvent) {
        if keyDown { engine.reset() }
        let source = CGEventSource(stateID: .hidSystemState)
        guard let event = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(shortcut.keyCode), keyDown: keyDown) else {
            return
        }
        event.flags = CGEventFlags(rawValue: shortcut.modifiers)
        event.setIntegerValueField(.keyboardEventAutorepeat, value: original.getIntegerValueField(.keyboardEventAutorepeat))
        event.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventMarker)
        event.post(tap: .cgSessionEventTap)
    }

    private func handleKeyDown(_ event: CGEvent) -> Unmanaged<CGEvent>? {
        guard settings.isVietnameseEnabled else {
            DiagnosticsRecorder.shared.key(.vietnameseOff, app: nil)
            return Unmanaged.passUnretained(event)
        }

        if IsSecureEventInputEnabled() {
            engine.reset()
            DiagnosticsRecorder.shared.key(.secureInput, app: nil)
            return Unmanaged.passUnretained(event)
        }

        let targetApp = resolveTargetApplication(for: event)
        let frontBundle = targetApp?.bundleIdentifier
        let targetPID = targetApp?.processIdentifier ?? 0
        let record = { (outcome: KeyOutcome) in DiagnosticsRecorder.shared.key(outcome, app: frontBundle) }

        // Typing into this app itself (the typing test): ask AppKit, not the
        // Accessibility API, which would wait on this very thread.
        let isOwnApp = targetPID == ProcessInfo.processInfo.processIdentifier
        let isSecureField = isOwnApp
            ? NSApp.keyWindow?.firstResponder is NSSecureTextField
                || (NSApp.keyWindow?.firstResponder as? NSText)?.delegate is NSSecureTextField
            : targetPID > 0 && isFocusInsideSecureTextField(pid: targetPID)
        if isSecureField {
            engine.reset()
            record(.secureTextField)
            return Unmanaged.passUnretained(event)
        }
        let isGameApp = frontBundle.map { cachedGameBundleIDs.contains($0) } ?? false
        let isExcludedApp = frontBundle.map { cachedExcludedBundleIDs.contains($0) } ?? false
        let keyCode = event.getIntegerValueField(.keyboardEventKeycode)

        if settings.gameModeEnabled && isGameApp {
            let allowBeforeKey = gameMode.shouldAllowVietnamese(
                for: frontBundle,
                gameModeEnabled: true,
                isGameApp: true
            )
            if keyCode == 36 || keyCode == 76 || keyCode == 53 {
                if allowBeforeKey && (keyCode == 36 || keyCode == 76) {
                    let result = engine.processCharacter("\n")
                    if result.didTransform {
                        sendReplacement(backspaceCount: result.backspaceCount, text: String(result.replacementText.dropLast()))
                    }
                } else {
                    engine.reset()
                }
                gameMode.handleKeyCode(keyCode)
                record(.gameMode)
                return Unmanaged.passUnretained(event)
            }
            if !allowBeforeKey {
                engine.reset()
                record(.gameMode)
                return Unmanaged.passUnretained(event)
            }
        } else {
            if gameMode.isChatting {
                gameMode.reset()
            }
            if isExcludedApp {
                engine.reset()
                record(.excludedApp)
                return Unmanaged.passUnretained(event)
            } else if settings.excludeIntegratedTerminals,
                      targetPID > 0,
                      isIDEWithIntegratedTerminal(bundleIdentifier: frontBundle),
                      isFocusInsideIntegratedTerminal(pid: targetPID) {
                engine.reset()
                record(.integratedTerminal)
                return Unmanaged.passUnretained(event)
            }
        }

        let flags = event.flags
        if flags.contains(.maskCommand) || flags.contains(.maskControl) || flags.contains(.maskAlternate) {
            engine.reset()
            record(.modifier)
            return Unmanaged.passUnretained(event)
        }

        if keyCode == 51 {
            engine.processBackspace()
            return Unmanaged.passUnretained(event)
        }

        if [36, 48, 53, 76, 123, 124, 125, 126].contains(keyCode) {
            if keyCode == 36 || keyCode == 48 || keyCode == 76 {
                let boundaryChar: Character = (keyCode == 48) ? "\t" : "\n"
                let result = engine.processCharacter(boundaryChar)
                if result.didTransform {
                    sendReplacement(backspaceCount: result.backspaceCount, text: String(result.replacementText.dropLast()))
                    return Unmanaged.passUnretained(event)
                }
            } else {
                engine.reset()
            }
            return Unmanaged.passUnretained(event)
        }

        guard let unicodeString = extractString(from: event), unicodeString.count == 1,
              let ch = unicodeString.first else {
            engine.reset()
            record(.noCharacter)
            return Unmanaged.passUnretained(event)
        }

        let result = engine.processCharacter(ch)
        guard result.didTransform else {
            record(.passedThrough)
            return Unmanaged.passUnretained(event)
        }
        record(.transformed)

        let extraBackspaces = browserAutocompleteExtraBackspace(
            backspaceCount: result.backspaceCount,
            bundleIdentifier: frontBundle,
            targetPID: targetPID
        )
        let clearSpotlightSuggestion = result.backspaceCount > 0 && spotlightSuggestionMayConsumeBackspace()
        sendReplacement(
            // While Spotlight floats above a browser, the target app is still the browser:
            // don't apply the browser's address-bar heuristic inside Spotlight.
            backspaceCount: result.backspaceCount + (clearSpotlightSuggestion ? 0 : extraBackspaces),
            text: result.replacementText,
            forwardDeleteFirst: clearSpotlightSuggestion
        )
        return nil
    }

    private func extractString(from event: CGEvent) -> String? {
        var length = 0
        var buffer = [UniChar](repeating: 0, count: 8)
        event.keyboardGetUnicodeString(maxStringLength: 8, actualStringLength: &length, unicodeString: &buffer)
        guard length > 0 else { return nil }
        return String(utf16CodeUnits: buffer, count: length)
    }

    private func resolveTargetApplication(for event: CGEvent) -> NSRunningApplication? {
        let targetPID = pid_t(event.getIntegerValueField(.eventTargetUnixProcessID))
        if targetPID > 0, let app = NSRunningApplication(processIdentifier: targetPID) {
            return app
        }
        return NSWorkspace.shared.frontmostApplication
    }

    private func isFocusInsideSecureTextField(pid: pid_t) -> Bool {
        let appElement = AXUIElementCreateApplication(pid)
        var focusedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXFocusedUIElementAttribute as CFString, &focusedRef) == .success,
              let focusedRef,
              CFGetTypeID(focusedRef) == AXUIElementGetTypeID() else {
            return false
        }
        let focused = unsafeBitCast(focusedRef, to: AXUIElement.self)

        var subroleRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(focused, kAXSubroleAttribute as CFString, &subroleRef) == .success,
           let subrole = subroleRef as? String,
           subrole == (kAXSecureTextFieldSubrole as String) {
            return true
        }

        var roleRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(focused, kAXRoleAttribute as CFString, &roleRef) == .success,
           let role = roleRef as? String,
           role == "AXSecureTextField" {
            return true
        }

        return false
    }

    // MARK: - Spotlight inline completion
    //
    // Spotlight's search field (hosted by the Siri process, bundle `com.apple.campo` on recent macOS)
    // draws its inline completion as an overlay, not as selected text, and the first Backspace only
    // dismisses that overlay — so "de" + "e" became "deê". Sending Forward Delete first dismisses the
    // overlay too and is a no-op on real text while the caret is at the end of the field.
    //
    // Measured constraints (see the Spotlight probes): keystrokes typed into Spotlight still carry the
    // previous app as target PID and frontmost app, and querying Spotlight's AX tree while typing makes
    // it time out or drop focus under fast typing. So detection uses only WindowServer state plus
    // the keys/clicks this tap already sees — no AX round-trip on the hot path.

    private static let spotlightHostBundleIDs = ["com.apple.campo", "com.apple.Spotlight"]
    /// The Spotlight window lingers on screen ~0.8 s after it is dismissed.
    private static let spotlightDismissGuard: CFTimeInterval = 1.0

    private func spotlightSuggestionMayConsumeBackspace() -> Bool {
        guard !spotlightCaretMoved, CFAbsoluteTimeGetCurrent() >= spotlightGuardUntil else {
            return false
        }
        return isSpotlightWindowOnScreen()
    }

    private func isSpotlightWindowOnScreen() -> Bool {
        let hostPIDs = Set(Self.spotlightHostBundleIDs.flatMap {
            NSRunningApplication.runningApplications(withBundleIdentifier: $0).map(\.processIdentifier)
        })
        guard !hostPIDs.isEmpty,
              let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
                as? [[String: Any]] else {
            return false
        }
        return windows.contains { window in
            let ownerPID = (window[kCGWindowOwnerPID as String] as? Int).map(pid_t.init) ?? 0
            let layer = window[kCGWindowLayer as String] as? Int ?? 0
            return layer > 0 && hostPIDs.contains(ownerPID)
        }
    }

    private func noteSpotlightKeyDown(_ event: CGEvent) {
        let keyCode = Int(event.getIntegerValueField(.keyboardEventKeycode))
        switch keyCode {
        case kVK_Space where event.flags.contains(.maskCommand):
            // Cmd+Space toggles Spotlight: closing if it is visible, opening (fresh caret at end) otherwise.
            if isSpotlightWindowOnScreen() {
                spotlightGuardUntil = CFAbsoluteTimeGetCurrent() + Self.spotlightDismissGuard
            } else {
                spotlightCaretMoved = false
                spotlightGuardUntil = 0
            }
        case kVK_Escape, kVK_Return, kVK_ANSI_KeypadEnter:
            spotlightGuardUntil = CFAbsoluteTimeGetCurrent() + Self.spotlightDismissGuard
        case kVK_LeftArrow, kVK_RightArrow, kVK_Home, kVK_End:
            // Caret may no longer be at the end; Forward Delete would eat the next character.
            spotlightCaretMoved = true
        default:
            break
        }
    }

    private func noteSpotlightMouseDown() {
        // A click either moves the caret inside Spotlight or dismisses it.
        spotlightCaretMoved = true
        spotlightGuardUntil = CFAbsoluteTimeGetCurrent() + Self.spotlightDismissGuard
    }

    private func isIDEWithIntegratedTerminal(bundleIdentifier: String?) -> Bool {
        guard let lower = bundleIdentifier?.lowercased() else { return false }
        return lower.contains("vscode")
            || lower.contains("cursor")
            || lower.contains("antigravity")
            || lower.contains("windsurf")
            || lower.contains("zed")
            || lower.contains("xcode")
            || lower.contains("jetbrains")
            || lower.contains("sublime")
            || lower.contains("positron")
            || lower.contains("nova")
            // AI apps with a built-in terminal pane (Claude, ChatGPT/Codex, Gemini, Kiro, Trae, Qoder)
            || lower.contains("anthropic")
            || lower.contains("openai")
            || lower.contains("gemini")
            || lower.contains("kiro")
            || lower.contains("trae")
            || lower.contains("qoder")
    }

    private func isFocusInsideIntegratedTerminal(pid: pid_t) -> Bool {
        let now = CFAbsoluteTimeGetCurrent()
        if pid == cachedTerminalPID && (now - cachedTerminalCheckTime < 0.25) {
            return cachedIsIntegratedTerminal
        }
        cachedTerminalPID = pid
        cachedTerminalCheckTime = now

        let appElement = AXUIElementCreateApplication(pid)
        if !enabledManualAXPids.contains(pid) {
            enabledManualAXPids.insert(pid)
            // Electron/Chromium apps (VS Code, Cursor, Antigravity) only expose xterm.js AX tree
            // when AXManualAccessibility is enabled.
            AXUIElementSetAttributeValue(appElement, "AXManualAccessibility" as CFString, kCFBooleanTrue)
        }

        var focusedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXFocusedUIElementAttribute as CFString, &focusedRef) == .success,
              let focusedRef else {
            cachedIsIntegratedTerminal = false
            return false
        }

        var current: AXUIElement? = (focusedRef as! AXUIElement)
        for _ in 0..<12 {
            guard let element = current else { break }
            if elementMatchesTerminal(element) {
                cachedIsIntegratedTerminal = true
                return true
            }
            var parentRef: CFTypeRef?
            if AXUIElementCopyAttributeValue(element, kAXParentAttribute as CFString, &parentRef) == .success,
               let parentRef {
                current = (parentRef as! AXUIElement)
            } else {
                current = nil
            }
        }

        cachedIsIntegratedTerminal = false
        return false
    }

    private func elementMatchesTerminal(_ element: AXUIElement) -> Bool {
        // Ignore top-level window/app titles so editing a file named "terminal.swift" doesn't trigger
        var roleRef: CFTypeRef?
        if AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &roleRef) == .success,
           let role = roleRef as? String,
           role == (kAXWindowRole as String) || role == (kAXApplicationRole as String) {
            return false
        }

        let attributes = [
            kAXDescriptionAttribute,
            kAXTitleAttribute,
            kAXRoleDescriptionAttribute,
            kAXIdentifierAttribute,
            "AXDOMClassList",
            "AXDOMIdentifier"
        ]
        for attr in attributes {
            var valueRef: CFTypeRef?
            guard AXUIElementCopyAttributeValue(element, attr as CFString, &valueRef) == .success,
                  let valueRef else { continue }

            if let str = valueRef as? String {
                let lower = str.lowercased()
                if lower.contains("xterm") || lower.contains("terminal") {
                    return true
                }
            } else if let list = valueRef as? [String] {
                for item in list {
                    let lower = item.lowercased()
                    if lower.contains("xterm") || lower.contains("terminal") {
                        return true
                    }
                }
            }
        }
        return false
    }

    private static let browserBundleIDs: Set<String> = [
        "com.google.Chrome",
        "com.apple.Safari",
        "company.thebrowser.Browser",
        "com.microsoft.edgemac",
        "org.mozilla.firefox",
        "com.brave.Browser",
        "com.operasoftware.Opera"
    ]

    /// On browser address bars (Chrome/Safari/Arc/Edge) with inline autocomplete,
    /// the highlighted suggestion consumes the first Backspace before deleting the typed character.
    private func browserAutocompleteExtraBackspace(
        backspaceCount: Int,
        bundleIdentifier: String?,
        targetPID: pid_t
    ) -> Int {
        guard backspaceCount > 0,
              let bundleIdentifier,
              Self.browserBundleIDs.contains(bundleIdentifier) else {
            return 0
        }
        let pid = targetPID > 0
            ? targetPID
            : (NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0)
        guard pid > 0 else {
            return 0
        }

        let appElement = AXUIElementCreateApplication(pid)
        var focusedRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(appElement, kAXFocusedUIElementAttribute as CFString, &focusedRef) == .success,
              let focusedRef else {
            return 0
        }
        let focused = focusedRef as! AXUIElement

        var roleRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(focused, kAXRoleAttribute as CFString, &roleRef) == .success,
              let role = roleRef as? String,
              role == (kAXTextFieldRole as String) || role == (kAXComboBoxRole as String) else {
            return 0
        }

        var rangeRef: CFTypeRef?
        guard AXUIElementCopyAttributeValue(focused, kAXSelectedTextRangeAttribute as CFString, &rangeRef) == .success,
              let rangeRef,
              CFGetTypeID(rangeRef) == AXValueGetTypeID() else {
            return 0
        }

        var cfRange = CFRange(location: 0, length: 0)
        if AXValueGetValue(rangeRef as! AXValue, .cfRange, &cfRange), cfRange.length > 0 {
            return 1
        }
        return 0
    }

    private func sendReplacement(backspaceCount: Int, text: String, forwardDeleteFirst: Bool = false) {
        let source = CGEventSource(stateID: .hidSystemState)

        if forwardDeleteFirst,
           let down = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ForwardDelete), keyDown: true),
           let up = CGEvent(keyboardEventSource: source, virtualKey: CGKeyCode(kVK_ForwardDelete), keyDown: false) {
            down.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventMarker)
            up.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventMarker)
            down.post(tap: .cgSessionEventTap)
            up.post(tap: .cgSessionEventTap)
        }

        for _ in 0..<backspaceCount {
            if let down = CGEvent(keyboardEventSource: source, virtualKey: 51, keyDown: true),
               let up = CGEvent(keyboardEventSource: source, virtualKey: 51, keyDown: false) {
                down.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventMarker)
                up.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventMarker)
                down.post(tap: .cgSessionEventTap)
                up.post(tap: .cgSessionEventTap)
            }
        }

        // Batch UTF-16 code units (up to 16 per CGEvent) to prevent event reordering in Electron/browsers
        let utf16 = Array(text.utf16)
        var offset = 0
        while offset < utf16.count {
            let end = min(offset + 16, utf16.count)
            var chunk = Array(utf16[offset..<end])
            if let down = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: true),
               let up = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: false) {
                down.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventMarker)
                up.setIntegerValueField(.eventSourceUserData, value: Self.syntheticEventMarker)
                down.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: &chunk)
                up.keyboardSetUnicodeString(stringLength: chunk.count, unicodeString: &chunk)
                down.post(tap: .cgSessionEventTap)
                up.post(tap: .cgSessionEventTap)
            }
            offset = end
        }
    }
}

@MainActor
private final class SmoothScrollAnimator {
    private var accumulator = SmoothScrollAccumulator()
    private var timer: DispatchSourceTimer?
    private let syntheticMarker: Int64

    init(syntheticMarker: Int64) {
        self.syntheticMarker = syntheticMarker
    }

    func enqueue(deltaY: Int64, deltaX: Int64, reverseScroll: Bool, speedMultiplier: Double) {
        accumulator.enqueue(
            deltaY: deltaY,
            deltaX: deltaX,
            reverseScroll: reverseScroll,
            speedMultiplier: speedMultiplier
        )
        startTimerIfNeeded()
    }

    func stop() {
        timer?.cancel()
        timer = nil
        accumulator.reset()
    }

    private func startTimerIfNeeded() {
        guard timer == nil else { return }
        let source = DispatchSource.makeTimerSource(queue: .main)
        source.schedule(deadline: .now(), repeating: .milliseconds(8)) // ~120 Hz
        source.setEventHandler { [weak self] in
            self?.tick()
        }
        timer = source
        source.resume()
    }

    private func tick() {
        guard let step = accumulator.nextStep() else {
            stop()
            return
        }

        if let scrollEvent = CGEvent(
            scrollWheelEvent2Source: nil,
            units: .pixel,
            wheelCount: 2,
            wheel1: step.pixelY,
            wheel2: step.pixelX,
            wheel3: 0
        ) {
            scrollEvent.setIntegerValueField(.scrollWheelEventIsContinuous, value: 1)
            scrollEvent.setIntegerValueField(.scrollWheelEventPointDeltaAxis1, value: Int64(step.pixelY))
            scrollEvent.setIntegerValueField(.scrollWheelEventPointDeltaAxis2, value: Int64(step.pixelX))
            scrollEvent.setIntegerValueField(.eventSourceUserData, value: syntheticMarker)
            scrollEvent.post(tap: .cgSessionEventTap)
        }
    }
}
