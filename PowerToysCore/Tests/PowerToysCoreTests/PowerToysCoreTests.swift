import Testing
import Foundation
@testable import PowerToysCore

@Suite("PowerToysCore Tests")
struct PowerToysCoreTests {
    @Test("Telex basic words and sentences")
    func telexBasic() {
        let engine = VietnameseEngine(inputMethod: .telex)
        #expect(engine.processString("tieesng Vieejt ") == "tiếng Việt ")
        #expect(engine.processString("dduwowngf ") == "đường ")
        #expect(engine.processString("thuwowr ") == "thuở ")
        #expect(engine.processString("quas ") == "quá ")
        #expect(engine.processString("gias ") == "giá ")
        #expect(engine.processString("gif ") == "gì ")
        #expect(engine.processString("w ") == "ư ")
    }

    @Test("Telex double-key undo for English words")
    func telexUndo() {
        let engine = VietnameseEngine(inputMethod: .telex)
        #expect(engine.processString("pass ") == "pas ")
        #expect(engine.processString("boss ") == "bos ")
        #expect(engine.processString("aaa ") == "aa ")
        #expect(engine.processString("ddd ") == "dd ")
        #expect(engine.processString("toansz ") == "toan ")
    }

    @Test("VNI basic words and undo")
    func vniBasic() {
        let engine = VietnameseEngine(inputMethod: .vni)
        #expect(engine.processString("tie6ng1 Vie6t5 ") == "tiếng Việt ")
        #expect(engine.processString("d9u7o7ng2 ") == "đường ")
        #expect(engine.processString("a8n ") == "ăn ")
        #expect(engine.processString("toan10 ") == "toan ")
    }

    @Test("Modern vs Traditional tone placement")
    func toneStyles() {
        let modern = VietnameseEngine(inputMethod: .telex, toneStyle: .modern)
        #expect(modern.processString("hoaf ") == "hòa ")
        #expect(modern.processString("thuys ") == "thúy ")

        let traditional = VietnameseEngine(inputMethod: .telex, toneStyle: .traditional)
        #expect(traditional.processString("hoaf ") == "hoà ")
        #expect(traditional.processString("thuys ") == "thuý ")
    }

    @Test("Macro expansion on word boundary")
    func macroExpansion() {
        let engine = VietnameseEngine(
            inputMethod: .telex,
            macrosEnabled: true,
            macros: [
                MacroEntry(trigger: "vn", replacement: "Việt Nam"),
                MacroEntry(trigger: "tks", replacement: "cảm ơn")
            ]
        )
        #expect(engine.processString("vn ") == "Việt Nam ")
        #expect(engine.processString("tks,") == "cảm ơn,")
    }

    @Test("App exclusion check")
    func appExclusion() {
        let defaults = UserDefaults(suiteName: "test.powertoys.\(UUID().uuidString)")!
        let store = SharedSettingsStore(defaults: defaults)
        #expect(store.isAppExcluded(bundleIdentifier: "com.apple.Terminal") == true)
        #expect(store.isAppExcluded(bundleIdentifier: "com.google.Chrome") == false)
    }

    @Test("Mouse scroll helper reverses discrete mouse wheel only")
    func mouseScrollHelper() {
        // Continuous trackpad -> untouched
        let trackpad = MouseScrollHelper.transform(
            deltaY: -10,
            deltaX: 0,
            isContinuous: true,
            reverseScroll: true,
            speedMultiplier: 2.0
        )
        #expect(trackpad.shouldModify == false)
        #expect(trackpad.deltaY == -10)

        // Discrete mouse wheel -> reversed & scaled
        let mouse = MouseScrollHelper.transform(
            deltaY: -3,
            deltaX: 0,
            isContinuous: false,
            reverseScroll: true,
            speedMultiplier: 2.0
        )
        #expect(mouse.shouldModify == true)
        #expect(mouse.deltaY == 6)
    }
}
