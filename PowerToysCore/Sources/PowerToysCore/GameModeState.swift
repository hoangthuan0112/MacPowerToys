import Foundation

/// Tracks whether the user is currently typing in an in-game chat box
/// (toggled by Enter / Numpad Enter, cancelled by Escape).
public struct GameModeState: Sendable {
    public private(set) var isChatting: Bool = false
    public private(set) var currentBundleID: String?

    public init() {}

    public mutating func shouldAllowVietnamese(
        for bundleIdentifier: String?,
        gameModeEnabled: Bool,
        isGameApp: Bool
    ) -> Bool {
        guard gameModeEnabled, isGameApp else {
            isChatting = false
            currentBundleID = bundleIdentifier
            return true
        }

        if bundleIdentifier != currentBundleID {
            isChatting = false
            currentBundleID = bundleIdentifier
        }

        return isChatting
    }

    public mutating func handleKeyCode(_ keyCode: Int64) {
        switch keyCode {
        case 36, 76: // Return or Numpad Enter
            isChatting.toggle()
        case 53: // Escape
            isChatting = false
        default:
            break
        }
    }

    public mutating func reset() {
        isChatting = false
    }
}
