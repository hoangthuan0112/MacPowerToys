import Foundation

/// How long "Keep Awake" stays on after it is turned on.
public enum KeepAwakeDuration: Int, Codable, CaseIterable, Sendable {
    case indefinitely = 0
    case minutes30 = 30
    case hour1 = 60
    case hours2 = 120
    case hours4 = 240
    case hours8 = 480

    public var displayName: String {
        switch self {
        case .indefinitely: return L10n.core("keepAwake.duration.indefinitely")
        case .minutes30: return L10n.core("keepAwake.duration.30m")
        case .hour1: return L10n.core("keepAwake.duration.1h")
        case .hours2: return L10n.core("keepAwake.duration.2h")
        case .hours4: return L10n.core("keepAwake.duration.4h")
        case .hours8: return L10n.core("keepAwake.duration.8h")
        }
    }

    /// The end date when started at `start`, or nil when it never ends.
    public func endDate(from start: Date) -> Date? {
        guard rawValue > 0 else { return nil }
        return start.addingTimeInterval(TimeInterval(rawValue * 60))
    }
}
