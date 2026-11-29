import Foundation

public struct MouseScrollTransform: Equatable, Sendable {
    public let deltaY: Int64
    public let deltaX: Int64
    public let shouldModify: Bool

    public init(deltaY: Int64, deltaX: Int64, shouldModify: Bool) {
        self.deltaY = deltaY
        self.deltaX = deltaX
        self.shouldModify = shouldModify
    }
}

/// Pure helper for transforming discrete external mouse scroll events
/// while leaving continuous Trackpad / Magic Mouse gestures untouched.
public enum MouseScrollHelper {
    public static func transform(
        deltaY: Int64,
        deltaX: Int64,
        isContinuous: Bool,
        reverseScroll: Bool,
        speedMultiplier: Double
    ) -> MouseScrollTransform {
        // Leave Trackpad / Magic Mouse continuous scroll events untouched
        guard !isContinuous else {
            return MouseScrollTransform(deltaY: deltaY, deltaX: deltaX, shouldModify: false)
        }

        let clampedSpeed = max(0.25, min(5.0, speedMultiplier))
        let sign: Double = reverseScroll ? -1.0 : 1.0

        func scale(_ delta: Int64) -> Int64 {
            guard delta != 0 else { return 0 }
            let scaled = Double(delta) * sign * clampedSpeed
            let rounded = Int64(scaled.rounded())
            if rounded == 0 {
                return delta > 0 ? (reverseScroll ? -1 : 1) : (reverseScroll ? 1 : -1)
            }
            return rounded
        }

        let newY = scale(deltaY)
        let newX = scale(deltaX)
        let changed = (newY != deltaY) || (newX != deltaX)
        return MouseScrollTransform(deltaY: newY, deltaX: newX, shouldModify: changed)
    }
}
