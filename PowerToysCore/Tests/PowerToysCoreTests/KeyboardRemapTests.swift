import Testing
import Foundation
@testable import PowerToysCore

@Suite("Keyboard remap")
struct KeyboardRemapTests {
    @Test("HID usage encoding matches hidutil format")
    func encoding() {
        #expect(HIDKey.capsLock.encoded == 0x700000039)
        #expect(HIDKey.leftCommand.encoded == 0x7000000E3)
        #expect(HIDKey.fn.encoded == 0xFF00000003)
    }

    @Test("UserKeyMapping JSON")
    func json() {
        let rules = [KeyRemapRule(from: .capsLock, to: .escape)]
        #expect(KeyboardRemapEncoder.userKeyMappingJSON(rules)
            == "{\"UserKeyMapping\":[{\"HIDKeyboardModifierMappingSrc\":30064771129,\"HIDKeyboardModifierMappingDst\":30064771113}]}")
        #expect(KeyboardRemapEncoder.userKeyMappingJSON([]) == "{\"UserKeyMapping\":[]}")
        #expect(KeyboardRemapEncoder.matchingJSON(vendorID: 1452, productID: 802) == "{\"VendorID\":1452,\"ProductID\":802}")
    }

    @Test("Effective rules drop identity and keep the last rule per source key")
    func effectiveRules() {
        let profile = KeyboardProfile(deviceKey: "1:2", deviceName: "K", rules: [
            KeyRemapRule(from: .capsLock, to: .escape),
            KeyRemapRule(from: .tab, to: .tab),
            KeyRemapRule(from: .capsLock, to: .leftControl)
        ])
        let effective = profile.effectiveRules
        #expect(effective.count == 1)
        #expect(effective.first?.to == .leftControl)
    }

    @Test("Profiles round-trip through settings")
    func persistence() throws {
        let suite = "test.keyboardRemap.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = SharedSettingsStore(defaults: defaults)
        #expect(store.keyboardProfiles.isEmpty)
        #expect(store.keyboardRemapEnabled == false)
        let preset = try #require(KeyboardRemapPreset.all.first { $0.id == "windows-layout" })
        store.keyboardProfiles = [KeyboardProfile(deviceKey: "1:2", deviceName: "K", rules: preset.makeRules())]
        #expect(store.keyboardProfiles.first?.rules.count == 4)
    }
}
