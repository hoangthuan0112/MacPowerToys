import AppKit
import SwiftUI

/// Listens for the next key press in the app's windows and swallows it.
/// Modifier keys (incl. Caps Lock and Fn) arrive as `flagsChanged`.
@MainActor
final class KeyPressRecorder: ObservableObject {
    enum Mode { case singleKey, shortcut }

    @Published private(set) var isRecording = false
    private var monitor: Any?
    private var onFinish: (() -> Void)?

    func start(mode: Mode, onStart: () -> Void = {}, onFinish: @escaping () -> Void = {},
               onKey: @escaping (UInt16, NSEvent.ModifierFlags) -> Void) {
        stop()
        onStart()
        isRecording = true
        self.onFinish = onFinish
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .flagsChanged]) { [weak self] event in
            guard let self, self.isRecording else { return event }
            let code = event.keyCode
            switch (mode, event.type) {
            case (_, .keyDown) where !event.isARepeat:
                onKey(code, event.modifierFlags)
                self.stop()
            case (.singleKey, .flagsChanged) where Self.isPress(event):
                onKey(code, [])
                self.stop()
            default:
                break
            }
            return nil
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if isRecording {
            isRecording = false
            onFinish?()
        }
        onFinish = nil
    }

    /// A `flagsChanged` for a modifier going down (Caps Lock toggles, so any change counts).
    private static func isPress(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags
        switch event.keyCode {
        case 0x39: return true
        case 0x38, 0x3C: return flags.contains(.shift)
        case 0x3B, 0x3E: return flags.contains(.control)
        case 0x3A, 0x3D: return flags.contains(.option)
        case 0x37, 0x36: return flags.contains(.command)
        case 0x3F: return flags.contains(.function)
        default: return false
        }
    }
}
