import Testing
import Foundation
@testable import PowerToysCore

@Suite("Keep Awake")
struct KeepAwakeTests {
    private func makeStore() -> SharedSettingsStore {
        let suite = "KeepAwakeTests.\(UUID().uuidString)"
        return SharedSettingsStore(defaults: UserDefaults(suiteName: suite)!)
    }

    @Test("Duration end dates")
    func endDates() {
        let start = Date(timeIntervalSince1970: 1_000)
        #expect(KeepAwakeDuration.indefinitely.endDate(from: start) == nil)
        #expect(KeepAwakeDuration.minutes30.endDate(from: start) == start.addingTimeInterval(1_800))
        #expect(KeepAwakeDuration.hours8.endDate(from: start) == start.addingTimeInterval(8 * 3_600))
    }

    @Test("Defaults: off, indefinite, display on")
    func defaults() {
        let store = makeStore()
        #expect(store.keepAwakeEnabled == false)
        #expect(store.keepAwakeDuration == .indefinitely)
        #expect(store.keepAwakeDisplayOn == true)
        #expect(store.keepAwakeUntil == nil)
    }

    @Test("Turning on starts a timed period; turning off clears it")
    func timedPeriod() {
        let store = makeStore()
        store.keepAwakeDuration = .hour1
        #expect(store.keepAwakeUntil == nil)

        store.keepAwakeEnabled = true
        let until = try? #require(store.keepAwakeUntil)
        #expect(until.map { abs($0.timeIntervalSinceNow - 3_600) < 5 } == true)

        store.keepAwakeDuration = .indefinitely
        #expect(store.keepAwakeUntil == nil)

        store.keepAwakeDuration = .minutes30
        #expect(store.keepAwakeUntil != nil)

        store.keepAwakeEnabled = false
        #expect(store.keepAwakeUntil == nil)
    }
}
