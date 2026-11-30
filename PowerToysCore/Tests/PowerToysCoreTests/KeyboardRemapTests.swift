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

    @Test("Captured key codes resolve to HID usages, preferring PC keys")
    func keyTable() {
        #expect(MacKeyTable.hidKey(forKeyCode: 0x39) == .capsLock)
        #expect(MacKeyTable.hidKey(forKeyCode: 0x00) == .keyboard(0x04))
        #expect(MacKeyTable.hidKey(forKeyCode: 0x69) == .printScreen)
        #expect(MacKeyTable.hidKey(forKeyCode: 0x3F) == .fn)
        #expect(MacKeyTable.keyCode(for: .f13) == 0x69)
        #expect(MacKeyTable.shortcutName(forKeyCode: 0x69) == "F13")
        #expect(KeyShortcut(keyCode: 0x15, modifiers: KeyShortcut.commandFlag | KeyShortcut.shiftFlag).displayName == "⇧⌘4")
    }

    @Test("Shortcut rules go through shared slot keys")
    func planner() throws {
        let copy = KeyShortcut(keyCode: 0x08, modifiers: KeyShortcut.commandFlag)
        let shot = KeyShortcut(keyCode: 0x15, modifiers: KeyShortcut.commandFlag | KeyShortcut.shiftFlag)
        let profiles = [
            KeyboardProfile(deviceKey: "1:2", deviceName: "A", rules: [
                KeyRemapRule(from: .capsLock, to: .escape),
                KeyRemapRule(from: .f13, shortcut: copy),
                KeyRemapRule(from: .printScreen, shortcut: shot)
            ]),
            KeyboardProfile(deviceKey: "3:4", deviceName: "B", rules: [
                KeyRemapRule(from: .application, shortcut: copy),
                KeyRemapRule(from: .capsLock, to: .f19) // F19 is now off limits as a slot
            ]),
            KeyboardProfile(deviceKey: "5:6", deviceName: "C", isEnabled: false, rules: [
                KeyRemapRule(from: .tab, shortcut: shot)
            ])
        ]
        let plan = KeyboardRemapPlanner.plan(enabled: true, profiles: profiles)
        let a = try #require(plan.hidPairs["1:2"])
        #expect(a.count == 3)
        #expect(a[0] == .init(from: .capsLock, to: .escape))
        #expect(a[1] == .init(from: .f13, to: .keyboard(0x6F))) // F20
        #expect(a[2] == .init(from: .printScreen, to: .keyboard(0x6D))) // F18, F19 skipped
        #expect(plan.hidPairs["3:4"]?.first == .init(from: .application, to: .keyboard(0x6F)))
        #expect(plan.hidPairs["5:6"] == nil)
        #expect(plan.shortcutSlots == [0x5A: copy, 0x4F: shot])
        #expect(KeyboardRemapPlanner.plan(enabled: false, profiles: profiles) == KeyboardRemapPlan())
    }

    @Test("Rules saved before shortcuts existed still decode")
    func legacyDecoding() throws {
        let json = #"{"id":"6F9619FF-8B86-D011-B42D-00C04FC964FF","from":{"usagePage":7,"usage":57},"to":{"usagePage":7,"usage":41}}"#
        let rule = try JSONDecoder().decode(KeyRemapRule.self, from: Data(json.utf8))
        #expect(rule.shortcut == nil)
        #expect(rule.to == .escape)
    }

    @Test("Keyboard display name resolves custom alias, then VID:PID catalog, then raw HID name")
    func displayNameResolution() {
        #expect(
            KeyboardProfile.resolvedDisplayName(
                rawName: "Akko keyboard",
                vendorID: 12625,
                productID: 16387,
                customName: "  Akko SPR 75  "
            ) == "Akko SPR 75"
        )
        #expect(
            KeyboardProfile.resolvedDisplayName(
                rawName: "Akko keyboard",
                vendorID: 12625,
                productID: 16387,
                customName: "   "
            ) == "Akko SPR 75"
        )
        #expect(
            KeyboardProfile.resolvedDisplayName(
                rawName: "Custom Mechanical",
                vendorID: 9999,
                productID: 1,
                customName: nil
            ) == "Custom Mechanical"
        )
    }

    @Test("Legacy KeyboardProfile without customName still decodes")
    func legacyProfileDecoding() throws {
        let json = #"{"deviceKey":"12625:16387","deviceName":"Akko keyboard","isEnabled":true,"rules":[]}"#
        let profile = try JSONDecoder().decode(KeyboardProfile.self, from: Data(json.utf8))
        #expect(profile.customName == nil)
        #expect(profile.deviceKey == "12625:16387")
    }

    @Test("Synced community keyboard catalog overrides built-in catalog and updates via CommunitySync")
    func syncedCatalogAndMerge() throws {
        let json = #"[{"id":"12625:16387","name":"Akko SPR 75"},{"id":"9999:1","name":"Custom Board"}]"#
        let incoming = try CommunitySync.decodeKnownKeyboards(from: Data(json.utf8))
        let merge = CommunitySync.mergeKnownKeyboards(
            existing: ["12625:16387": "Old Name"],
            incoming: incoming
        )
        #expect(merge.addedCount == 1)
        #expect(merge.updatedCount == 1)
        #expect(merge.addedIDs == ["9999:1"])
        #expect(merge.merged["12625:16387"] == "Akko SPR 75")
        #expect(merge.merged["9999:1"] == "Custom Board")

        // A remote catalog identical to the bundled one adds nothing to the synced catalog.
        let builtIn = ["12625:16387": "Akko SPR 75", "9999:1": "Custom Board"]
        let sameAsBuiltIn = CommunitySync.mergeKnownKeyboards(existing: [:], incoming: incoming, builtIn: builtIn)
        #expect(sameAsBuiltIn.merged.isEmpty)
        #expect(sameAsBuiltIn.addedCount == 0 && sameAsBuiltIn.updatedCount == 0)

        // Overrides that now match the bundled name are dropped; dismissed keys are skipped.
        let cleaned = CommunitySync.mergeKnownKeyboards(
            existing: ["12625:16387": "Old Name"],
            incoming: incoming,
            builtIn: ["12625:16387": "Akko SPR 75"],
            dismissedIDs: ["9999:1"]
        )
        #expect(cleaned.merged.isEmpty)
        #expect(cleaned.updatedCount == 1)
        #expect(CommunitySync.pruneKnownKeyboards(["a": "x", "b": "y"], builtIn: ["a": "x"]) == ["b": "y"])

        #expect(
            KeyboardProfile.resolvedDisplayName(
                rawName: "Akko keyboard",
                vendorID: 12625,
                productID: 16387,
                customName: nil,
                syncedCatalog: merge.merged
            ) == "Akko SPR 75"
        )
    }
}
