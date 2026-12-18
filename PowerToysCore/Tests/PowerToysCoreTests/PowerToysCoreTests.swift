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
        #expect(engine.processString("chuaw ") == "chưa ")
        #expect(engine.processString("thuawf ") == "thừa ")
        #expect(engine.processString("cuawr ") == "cửa ")
        #expect(engine.processString("quawn ") == "quăn ")
        #expect(engine.processString("quas ") == "quá ")
        #expect(engine.processString("gias ") == "giá ")
        #expect(engine.processString("gif ") == "gì ")
        #expect(engine.processString("w ") == "ư ")
    }

    @Test("Telex double-key undo for English words")
    func telexUndo() {
        let engine = VietnameseEngine(inputMethod: .telex)
        #expect(engine.processString("tess ") == "tes ")
        #expect(engine.processString("tesst ") == "test ")
        #expect(engine.processString("tesss ") == "tess ")
        #expect(engine.processString("TeSS ") == "TeS ")
        #expect(engine.processString("pass ") == "pas ")
        #expect(engine.processString("passs ") == "pass ")
        #expect(engine.processString("boss ") == "bos ")
        #expect(engine.processString("aaa ") == "aa ")
        #expect(engine.processString("aaaa ") == "aaa ")
        #expect(engine.processString("ddd ") == "dd ")
        #expect(engine.processString("dddd ") == "ddd ")
        #expect(engine.processString("aww ") == "aw ")
        #expect(engine.processString("uww ") == "uw ")
        #expect(engine.processString("ww ") == "w ")
        #expect(engine.processString("WW ") == "W ")
        #expect(engine.processString("www ") == "ww ")
        #expect(engine.processString("tww ") == "tw ")
        #expect(engine.processString("wword ") == "word ")
        #expect(engine.processString("toanss ") == "toans ")
        #expect(engine.processString("toansz ") == "toan ")
    }

    @Test("VNI basic words and undo")
    func vniBasic() {
        let engine = VietnameseEngine(inputMethod: .vni)
        #expect(engine.processString("tie6ng1 Vie6t5 ") == "tiếng Việt ")
        #expect(engine.processString("d9u7o7ng2 ") == "đường ")
        #expect(engine.processString("a8n ") == "ăn ")
        #expect(engine.processString("toan10 ") == "toan ")
        #expect(engine.processString("toan11 ") == "toan1 ")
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

    @Test("VIQR, Simple Telex, Mixed, and Custom input methods")
    func extraInputMethods() {
        let viqr = VietnameseEngine(inputMethod: .viqr)
        #expect(viqr.processString("tie^'ng Vie^.t dd+ ") == "tiếng Việt đ+ ")
        #expect(viqr.processString("ddu+o+ng` ") == "đường ")
        #expect(viqr.processString("a(n ") == "ăn ")

        let simpleTelex = VietnameseEngine(inputMethod: .simpleTelex)
        #expect(simpleTelex.processString("w ") == "w ")
        #expect(simpleTelex.processString("tieesng ") == "tiếng ")

        let mixed = VietnameseEngine(inputMethod: .mixed)
        #expect(mixed.processString("tieesng Vie6t5 ") == "tiếng Việt ")

        let custom = VietnameseEngine(
            inputMethod: .custom,
            customMapping: CustomKeyMapping(acute: "1", circumflex: "a", dStroke: "d")
        )
        #expect(custom.processString("taan1 dd ") == "tấn đ ")
    }

    @Test("All 6 character encodings output correctly")
    func characterEncodings() {
        let nfd = VietnameseEngine(inputMethod: .telex, characterEncoding: .unicodeNFD)
        #expect(nfd.processString("toans ") == "toa\u{0301}n ")

        let cp1258 = VietnameseEngine(inputMethod: .telex, characterEncoding: .cp1258)
        #expect(cp1258.processString("tieesng ") == "ti\u{00EA}\u{0301}ng ")

        let viqrOut = VietnameseEngine(inputMethod: .telex, characterEncoding: .viqr)
        #expect(viqrOut.processString("tieesng Vieejt ") == "tie^'ng Vie^.t ")

        let vniOut = VietnameseEngine(inputMethod: .telex, characterEncoding: .vniWindows)
        #expect(vniOut.processString("ddas ") == "ñaù ")

        let tcvn3Out = VietnameseEngine(inputMethod: .telex, characterEncoding: .tcvn3)
        #expect(tcvn3Out.processString("ddas ") == "®¸ ")
    }

    @Test("SmoothScrollAccumulator interpolates and converges to idle")
    func smoothScrollAccumulator() {
        var acc = SmoothScrollAccumulator(pixelsPerLine: 18.0, decayFactor: 0.25)
        acc.enqueue(deltaY: -3, deltaX: 0, reverseScroll: true, speedMultiplier: 1.0)
        #expect(acc.isIdle == false)
        #expect(acc.pendingY == 54.0)

        var totalEmitted: Int32 = 0
        var steps = 0
        while let step = acc.nextStep() {
            totalEmitted += step.pixelY
            steps += 1
            if steps > 100 { break }
        }

        #expect(steps > 3)
        #expect(totalEmitted == 54)
        #expect(acc.isIdle == true)
    }

    @Test("GameModeState toggles Vietnamese on Enter and disables on Esc or app switch")
    func gameModeState() {
        var gm = GameModeState()
        let lol = "com.riotgames.LeagueofLegends.GameClient"

        // Gameplay -> Vietnamese off
        #expect(gm.shouldAllowVietnamese(for: lol, gameModeEnabled: true, isGameApp: true) == false)

        // Press Enter -> chat opens -> Vietnamese on
        gm.handleKeyCode(36)
        #expect(gm.shouldAllowVietnamese(for: lol, gameModeEnabled: true, isGameApp: true) == true)

        // Press Enter -> message sent -> Vietnamese off
        gm.handleKeyCode(36)
        #expect(gm.shouldAllowVietnamese(for: lol, gameModeEnabled: true, isGameApp: true) == false)

        // Press Numpad Enter -> chat opens, Esc -> closes
        gm.handleKeyCode(76)
        #expect(gm.shouldAllowVietnamese(for: lol, gameModeEnabled: true, isGameApp: true) == true)
        gm.handleKeyCode(53)
        #expect(gm.shouldAllowVietnamese(for: lol, gameModeEnabled: true, isGameApp: true) == false)

        // Switching to another app resets chat state
        gm.handleKeyCode(36)
        #expect(gm.shouldAllowVietnamese(for: "com.apple.Safari", gameModeEnabled: true, isGameApp: false) == true)
        #expect(gm.shouldAllowVietnamese(for: lol, gameModeEnabled: true, isGameApp: true) == false)
    }

    @Test("English & non-Vietnamese words are never corrupted with invalid Vietnamese accents")
    func englishAndInvalidSyllableProtection() {
        let engine = VietnameseEngine(inputMethod: .telex)

        // User's exact reported cases
        #expect(engine.processString("contr ") == "contr ")
        #expect(engine.processString("contro ") == "contro ")
        #expect(engine.processString("control ") == "control ")

        // Common English / programming words
        #expect(engine.processString("windows ") == "windows ")
        #expect(engine.processString("export ") == "export ")
        #expect(engine.processString("import ") == "import ")
        #expect(engine.processString("return ") == "return ")
        #expect(engine.processString("github ") == "github ")
        #expect(engine.processString("swift ") == "swift ")
        #expect(engine.processString("print ") == "print ")
        #expect(engine.processString("struct ") == "struct ")
        #expect(engine.processString("string ") == "string ")
        #expect(engine.processString("button ") == "button ")
        #expect(engine.processString("center ") == "center ")
        #expect(engine.processString("case ") == "case ")
        #expect(engine.processString("server ") == "server ")
        #expect(engine.processString("arrray ") == "array ")
        #expect(engine.processString("firefox ") == "firefox ")

        // Ensure real complex Vietnamese words still work 100%
        #expect(engine.processString("giuowngf ") == "giường ")
        #expect(engine.processString("nghieeng ") == "nghiêng ")
        #expect(engine.processString("khachs ") == "khách ")
        #expect(engine.processString("majt ") == "mạt ")
        #expect(engine.processString("nguowif ") == "người ")
    }

    @Test("Auto-promote 'ưo' + coda/trailing vowel to 'ươ' and reject 'ưo' + coda in validator")
    func uoHornPromotion() {
        let engine = VietnameseEngine(inputMethod: .telex)
        #expect(engine.processString("dduwocj ") == "được ")
        #expect(engine.processString("dduwojc ") == "được ")
        #expect(engine.processString("dduwoj c") == "đựo c")
        #expect(engine.processString("luwongj ") == "lượng ")
        #expect(engine.processString("truwocs ") == "trước ")
        #expect(engine.processString("tuwoi ") == "tươi ")
        #expect(engine.processString("ruwouj ") == "rượu ")
        #expect(engine.processString("muwonj ") == "mượn ")

        // Validator must reject 'ưo' + coda (like 'đựoc')
        #expect(VietnameseValidator.isValidSyllable(
            bases: ["d", "u", "o", "c"],
            modifiers: [.none, .horn, .none, .none],
            isDStrokes: [true, false, false, false],
            tone: .dot
        ) == false)
        #expect(VietnameseValidator.isValidSyllable(
            bases: ["d", "u", "o", "c"],
            modifiers: [.none, .horn, .horn, .none],
            isDStrokes: [true, false, false, false],
            tone: .dot
        ) == true)
    }

    @Test("Backspace syncs rawChars and restores word history across word boundary")
    func backspaceAndWordHistory() {
        let engine = VietnameseEngine(inputMethod: .telex)

        // Helper to simulate typing + backspace ('<')
        func simulate(_ seq: String) -> String {
            engine.reset()
            var out = ""
            for ch in seq {
                if ch == "<" {
                    engine.processBackspace()
                    if !out.isEmpty { out.removeLast() }
                    continue
                }
                let res = engine.processCharacter(ch)
                if !res.didTransform {
                    out.append(ch)
                } else {
                    if res.backspaceCount > 0 {
                        out.removeLast(min(res.backspaceCount, out.count))
                    }
                    out.append(res.replacementText)
                }
            }
            return out
        }

        // Backspace across space -> edit tone of previous word
        #expect(simulate("tieesng <f ") == "tiềng ")
        // Multiple spaces then backspace back into word
        #expect(simulate("toan  <<s ") == "toán ")
        // Backspace inside accented word then continue typing
        #expect(simulate("tieens<t ") == "tiết ")
        // Backspace then type invalid coda letter -> rawChars stays in sync
        #expect(simulate("toans<l ") == "toasl ")
        // Backspace after double-key undo -> rawChars stays synced to undone word
        #expect(simulate("tess<t ") == "tet ")
        // Mistyped extra tone key, Backspace it, then re-apply the tone -> tone comes back
        #expect(simulate("caiss<s ") == "cái ")
        #expect(simulate("tess<s ") == "té ")
        #expect(simulate("vieetjj<j ") == "việt ")
        #expect(simulate("ddd<d ") == "đ ")
        #expect(simulate("dduwowcjj<j ") == "được ")
        #expect(simulate("tieengs Vieetjj<j ") == "tiếng Việt ")
        // Same flow in VNI
        engine.inputMethod = .vni
        #expect(simulate("cai11<1 ") == "cái ")
        engine.inputMethod = .telex
        // Literal keystrokes that don't replay to the same text stay literal
        #expect(simulate("contr<x ") == "contx ")
    }

    @Test("A switched-off app stays listed but is not excluded, and old lists decode as on")
    func excludedAppSwitch() throws {
        let legacy = Data(#"[{"id":"com.apple.Terminal","name":"Terminal"}]"#.utf8)
        let decoded = try JSONDecoder().decode([ExcludedApp].self, from: legacy)
        #expect(decoded.first?.isEnabled == true)

        // Only an app that is off carries the key, so exports keep the community files' shape.
        let onJSON = String(decoding: try JSONEncoder().encode(ExcludedApp(id: "a", name: "A")), as: UTF8.self)
        #expect(!onJSON.contains("isEnabled"))
        let off = ExcludedApp(id: "a", name: "A", isEnabled: false)
        let roundTrip = try JSONDecoder().decode(ExcludedApp.self, from: JSONEncoder().encode(off))
        #expect(roundTrip == off)

        let suite = "excludedAppSwitch.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = SharedSettingsStore(defaults: defaults)
        store.excludedApps = [
            ExcludedApp(id: "com.apple.iphonesimulator", name: "Simulator", isEnabled: false),
            ExcludedApp(id: "com.apple.Terminal", name: "Terminal")
        ]
        #expect(!store.isAppExcluded(bundleIdentifier: "com.apple.iphonesimulator"))
        #expect(store.isAppExcluded(bundleIdentifier: "com.apple.Terminal"))
        #expect(SharedSettingsStore.defaultExcludedApps.contains { $0.id == "com.apple.iphonesimulator" })
    }

    @Test("CommunitySync decodes JSON and merges apps/macros without overriding dismissed or existing items")
    func communitySyncMergeAndDecode() throws {
        let existingApps = [ExcludedApp(id: "com.apple.Terminal", name: "Terminal")]
        let incomingApps = [
            ExcludedApp(id: "com.apple.Terminal", name: "Terminal"),
            ExcludedApp(id: "dev.warp.Warp-Stable", name: "Warp"),
            ExcludedApp(id: "com.1password.1password", name: "1Password")
        ]
        let dismissed: Set<String> = ["com.1password.1password"]

        let appMerge = CommunitySync.mergeApps(existing: existingApps, incoming: incomingApps, dismissedIDs: dismissed)
        #expect(appMerge.addedCount == 1)
        #expect(appMerge.merged.map(\.id) == ["com.apple.Terminal", "dev.warp.Warp-Stable"])
        #expect(appMerge.addedIDs == ["dev.warp.Warp-Stable"])

        // Macro JSON without explicit "id" field must decode cleanly
        let macroJSON = Data(#"[{"trigger":"dc","replacement":"được"},{"trigger":"ko","replacement":"không"}]"#.utf8)
        let decodedMacros = try CommunitySync.decodeMacros(from: macroJSON)
        #expect(decodedMacros.count == 2)

        let existingMacros = [MacroEntry(trigger: "dc", replacement: "custom")]
        let macroMerge = CommunitySync.mergeMacros(existing: existingMacros, incoming: decodedMacros)
        #expect(macroMerge.addedCount == 1)
        #expect(macroMerge.merged.first(where: { $0.trigger == "dc" })?.replacement == "custom")
        #expect(macroMerge.merged.first(where: { $0.trigger == "ko" })?.replacement == "không")
        #expect(macroMerge.addedTriggers == ["ko"])

        let dismissedMacroMerge = CommunitySync.mergeMacros(existing: [], incoming: decodedMacros, dismissedTriggers: ["ko"])
        #expect(dismissedMacroMerge.addedTriggers == ["dc"])

        // Sync provenance round-trips through the settings store
        let suite = "test.syncProvenance.\(UUID().uuidString)"
        let store = SharedSettingsStore(defaults: UserDefaults(suiteName: suite)!)
        store.setSyncedIDs(["dev.warp.Warp-Stable"], for: .gameApps)
        store.setDismissedIDs(["ko"], for: .macros)
        store.dismissedGameAppIDs = ["x"]
        #expect(store.syncedIDs(for: .gameApps) == ["dev.warp.Warp-Stable"])
        #expect(store.dismissedIDs(for: .macros) == ["ko"])
        #expect(store.dismissedIDs(for: .gameApps) == ["x"])
        UserDefaults().removePersistentDomain(forName: suite)
    }

    @Test("Comprehensive Vietnamese syllable, diphthong, triphthong, and typing order coverage")
    func comprehensiveVietnameseCoverage() {
        let telex = VietnameseEngine(inputMethod: .telex)
        let vni = VietnameseEngine(inputMethod: .vni)

        // 1. All diphthongs & triphthongs with various typing orders
        let telexCases: [(String, String)] = [
            // uyê + coda (both inline 'ee' and end-of-word 'e')
            ("chuyeen ", "chuyên "),
            ("chuyenef ", "chuyền "),
            ("tuyeenr ", "tuyển "),
            ("quyeets ", "quyết "),
            ("nguyeexn ", "nguyễn "),
            ("huyeenf ", "huyền "),
            ("khuyeens ", "khuyến "),

            // ươu / ươi with w at different positions
            ("huwowu ", "hươu "),
            ("huouw ", "hươu "),
            ("ruwowuj ", "rượu "),
            ("ruouwj ", "rượu "),
            ("nguowif ", "người "),
            ("nguoifw ", "người "),
            ("nguoiwf ", "người "),
            ("tuowif ", "tười "),
            ("tuoiwf ", "tười "),
            ("luowix ", "lưỡi "),
            ("luoixw ", "lưỡi "),

            // uôi with circumflex/tone at different positions
            ("cuooi ", "cuôi "),
            ("cuoois ", "cuối "),
            ("cuoios ", "cuối "),
            ("cuoiso ", "cuối "),
            ("cuoiso", "cuối"),
            ("chuooix ", "chuỗi "),
            ("chuoios ", "chuối "),
            ("muoois ", "muối "),
            ("tuooir ", "tuổi "),
            ("buoiro ", "buổi "),
            ("nuooi ", "nuôi "),
            ("xuooi ", "xuôi "),
            ("dduooi ", "đuôi "),
            ("Cuoois ", "Cuối "),

            // iêu / yêu with second 'e' at end
            ("tieeus ", "tiếu "),
            ("tieues ", "tiếu "),
            ("yeeus ", "yếu "),
            ("yeues ", "yếu "),

            // uâ / oă / uă with modifier at end
            ("tuaanf ", "tuần "),
            ("tuanaf ", "tuần "),
            ("xuaan ", "xuân "),
            ("xuanaf ", "xuần "),
            ("hoacwj ", "hoặc "),
            ("quawnf ", "quằn "),
            ("quanwf ", "quằn "),

            // gi / qu special onsets
            ("gif ", "gì "),
            ("giaf ", "già "),
            ("giuwax ", "giữa "),
            ("gieengs ", "giếng "),
            ("giuowngf ", "giường "),
            ("quar ", "quả "),
            ("quas ", "quá "),
            ("quoocs ", "quốc "),
            ("quocos ", "quốc "),
            ("quee ", "quê "),
            ("queef ", "quề "),

            // Complex triphthongs & tone placement
            ("khuys ", "khúy "),
            ("khuyur ", "khuỷu "),
            ("ngoanwf ", "ngoằn "),
            ("ngoeof ", "ngoèo "),
            ("oais ", "oái "),
            ("oaos ", "oáo "),
            ("oays ", "oáy "),
            ("oeos ", "oéo "),
            ("uais ", "uái "),
            ("uaos ", "uáo "),
            ("uays ", "uáy "),
            ("uayas ", "uấy "),
            ("uyas ", "uýa "),
            ("uyus ", "uýu "),
            ("xoong ", "xông "),
            ("xooong ", "xoong "),

            // Tone before coda vs after coda
            ("toans ", "toán "),
            ("toasn ", "toán "),
            ("tieengs ", "tiếng "),
            ("tieesng ", "tiếng "),
            ("dduowcj ", "được "),
            ("dduwocj ", "được "),
            ("dduocwj ", "được "),
        ]

        for (input, expected) in telexCases {
            #expect(telex.processString(input) == expected, "Telex failed for \(input)")
        }

        // 2. VNI equivalent cases
        let vniCases: [(String, String)] = [
            ("chuye6n2 ", "chuyền "),
            ("quye6t1 ", "quyết "),
            ("hu7o7u ", "hươu "),
            ("ru7o7u5 ", "rượu "),
            ("nguo7i2 ", "người "),
            ("tua6n2 ", "tuần "),
            ("hoac85 ", "hoặc "),
            ("giu7a4 ", "giữa "),
            ("quo6c1 ", "quốc "),
            ("d9u7o7c5 ", "được "),
            ("cuo6i1 ", "cuối "),
            ("cuoi61 ", "cuối "),
            ("tuoi63 ", "tuổi "),
        ]

        for (input, expected) in vniCases {
            #expect(vni.processString(input) == expected, "VNI failed for \(input)")
        }
    }

    @Test("AppLanguage resolves system and explicit locales and persists in SharedSettingsStore")
    func appLanguageResolutionAndPersistence() {
        #expect(L10n.resolvedLanguageCode(for: .system, preferredLanguages: ["vi-VN", "en-US"]) == "vi")
        #expect(L10n.resolvedLanguageCode(for: .system, preferredLanguages: ["vi", "en"]) == "vi")
        #expect(L10n.resolvedLanguageCode(for: .system, preferredLanguages: ["en-US", "vi-VN"]) == "en")
        #expect(L10n.resolvedLanguageCode(for: .system, preferredLanguages: ["ja-JP"]) == "en")
        #expect(L10n.resolvedLanguageCode(for: .english, preferredLanguages: ["vi-VN"]) == "en")
        #expect(L10n.resolvedLanguageCode(for: .vietnamese, preferredLanguages: ["en-US"]) == "vi")

        let suiteName = "com.macpowertoys.tests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = SharedSettingsStore(defaults: defaults)
        #expect(store.appLanguage == .system)
        store.appLanguage = .english
        #expect(store.appLanguage == .english)
        store.appLanguage = .vietnamese
        #expect(store.appLanguage == .vietnamese)
    }
}
