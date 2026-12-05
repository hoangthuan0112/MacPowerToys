import Foundation
import IOKit.pwr_mgt

/// Holds an IOKit power assertion that keeps the Mac (and optionally the display) from idle sleep,
/// and ends it when the period runs out.
@MainActor
final class KeepAwakeManager {
    /// Called on the main actor when a timed period ends.
    var onExpired: (() -> Void)?

    private var assertionID: IOPMAssertionID = 0
    private var assertionKeepsDisplayOn: Bool?
    private var expiryTimer: Timer?

    var isActive: Bool { assertionKeepsDisplayOn != nil }

    /// Brings the assertion in line with the settings. `until` nil means no end.
    func apply(enabled: Bool, keepDisplayOn: Bool, until: Date?) {
        expiryTimer?.invalidate()
        expiryTimer = nil

        if let until, until <= Date() {
            release()
            if enabled { onExpired?() }
            return
        }
        guard enabled else {
            release()
            return
        }

        if assertionKeepsDisplayOn != keepDisplayOn {
            release()
            let type = keepDisplayOn
                ? kIOPMAssertionTypePreventUserIdleDisplaySleep
                : kIOPMAssertionTypePreventUserIdleSystemSleep
            var id: IOPMAssertionID = 0
            let result = IOPMAssertionCreateWithName(
                type as CFString,
                IOPMAssertionLevel(kIOPMAssertionLevelOn),
                "Mac PowerToys: Keep Awake" as CFString,
                &id
            )
            if result == kIOReturnSuccess {
                assertionID = id
                assertionKeepsDisplayOn = keepDisplayOn
            }
        }

        if let until {
            let timer = Timer(fire: until, interval: 0, repeats: false) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.release()
                    self.onExpired?()
                }
            }
            RunLoop.main.add(timer, forMode: .common)
            expiryTimer = timer
        }
    }

    func release() {
        guard assertionKeepsDisplayOn != nil else { return }
        IOPMAssertionRelease(assertionID)
        assertionID = 0
        assertionKeepsDisplayOn = nil
    }
}
