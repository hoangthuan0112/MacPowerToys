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

/// Pure accumulator for smooth scrolling interpolation of discrete mouse wheel ticks.
public struct SmoothScrollAccumulator: Sendable {
    public private(set) var pendingY: Double = 0
    public private(set) var pendingX: Double = 0

    private let pixelsPerLine: Double
    private let decayFactor: Double

    public init(pixelsPerLine: Double = 18.0, decayFactor: Double = 0.24) {
        self.pixelsPerLine = pixelsPerLine
        self.decayFactor = decayFactor
    }

    public var isIdle: Bool {
        abs(pendingY) < 0.5 && abs(pendingX) < 0.5
    }

    public mutating func enqueue(
        deltaY: Int64,
        deltaX: Int64,
        reverseScroll: Bool,
        speedMultiplier: Double
    ) {
        let clampedSpeed = max(0.25, min(5.0, speedMultiplier))
        let sign: Double = reverseScroll ? -1.0 : 1.0
        pendingY += Double(deltaY) * sign * clampedSpeed * pixelsPerLine
        pendingX += Double(deltaX) * sign * clampedSpeed * pixelsPerLine
    }

    /// Advances one animation frame and returns the integer pixel deltas to emit.
    public mutating func nextStep() -> (pixelY: Int32, pixelX: Int32)? {
        guard !isIdle else {
            pendingY = 0
            pendingX = 0
            return nil
        }

        func stepAxis(_ pending: inout Double) -> Int32 {
            guard abs(pending) >= 0.5 else {
                pending = 0
                return 0
            }
            var step = (pending * decayFactor).rounded()
            if step == 0 {
                step = pending > 0 ? 1 : -1
            }
            if abs(step) > abs(pending) {
                step = pending.rounded()
            }
            pending -= step
            if abs(pending) < 0.5 {
                pending = 0
            }
            return Int32(step)
        }

        let py = stepAxis(&pendingY)
        let px = stepAxis(&pendingX)
        if py == 0 && px == 0 {
            return nil
        }
        return (py, px)
    }

    public mutating func reset() {
        pendingY = 0
        pendingX = 0
    }
}
