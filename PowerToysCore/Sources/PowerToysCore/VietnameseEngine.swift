import Foundation

public struct EngineResult: Equatable, Sendable {
    public let backspaceCount: Int
    public let replacementText: String
    public let didTransform: Bool

    public init(backspaceCount: Int, replacementText: String, didTransform: Bool) {
        self.backspaceCount = backspaceCount
        self.replacementText = replacementText
        self.didTransform = didTransform
    }

    public static let passThrough = EngineResult(backspaceCount: 0, replacementText: "", didTransform: false)
}

public final class VietnameseEngine: @unchecked Sendable {
    private struct CharUnit: Equatable {
        var base: Character // lowercase ASCII a-z
        var isUppercase: Bool
        var modifier: VowelModifier = .none
        var isDStroke: Bool = false
        var modifierTrigger: Character?
        var dStrokeTrigger: Character?
        var isStandaloneW: Bool = false
    }

    private struct WordSnapshot {
        var units: [CharUnit]
        var rawChars: [Character]
        var isNonVietnamese: Bool
        var currentTone: Tone
        var displayedWord: String
        var lastToneTrigger: Character?
        var lastModifierUndoKey: Character?
        var trailingBoundaries: Int
    }

    public var inputMethod: InputMethod
    public var characterEncoding: CharacterEncoding
    public var customMapping: CustomKeyMapping
    public var toneStyle: TonePlacementStyle
    public var macrosEnabled: Bool
    public var macros: [MacroEntry]

    private var units: [CharUnit] = []
    private var rawChars: [Character] = []
    private var isNonVietnamese: Bool = false
    private var currentTone: Tone = .none
    private var displayedWord: String = ""
    private var lastToneTrigger: Character?
    private var lastModifierUndoKey: Character?
    private var lastTransformWasUndo = false
    private var history: [WordSnapshot] = []

    public init(
        inputMethod: InputMethod = .telex,
        characterEncoding: CharacterEncoding = .unicode,
        customMapping: CustomKeyMapping = CustomKeyMapping(),
        toneStyle: TonePlacementStyle = .modern,
        macrosEnabled: Bool = true,
        macros: [MacroEntry] = []
    ) {
        self.inputMethod = inputMethod
        self.characterEncoding = characterEncoding
        self.customMapping = customMapping
        self.toneStyle = toneStyle
        self.macrosEnabled = macrosEnabled
        self.macros = macros
    }

    public func reset() {
        clearCurrentWord()
        history.removeAll()
    }

    private func clearCurrentWord() {
        units.removeAll()
        rawChars.removeAll()
        isNonVietnamese = false
        currentTone = .none
        displayedWord = ""
        lastToneTrigger = nil
        lastModifierUndoKey = nil
    }

    private func pushHistoryOnBoundary() {
        if !units.isEmpty || !rawChars.isEmpty {
            let snap = WordSnapshot(
                units: units,
                rawChars: rawChars,
                isNonVietnamese: isNonVietnamese,
                currentTone: currentTone,
                displayedWord: displayedWord,
                lastToneTrigger: lastToneTrigger,
                lastModifierUndoKey: lastModifierUndoKey,
                trailingBoundaries: 1
            )
            history.append(snap)
            if history.count > 5 {
                history.removeFirst(history.count - 5)
            }
        } else if !history.isEmpty {
            history[history.count - 1].trailingBoundaries += 1
        }
        clearCurrentWord()
    }

    private func rebuildRawCharsFromState() {
        var rebuilt: [Character] = []
        for unit in units {
            if unit.isStandaloneW {
                rebuilt.append(unit.isUppercase ? "W" : "w")
                continue
            }
            let baseChar: Character = unit.isUppercase
                ? Character(String(unit.base).uppercased())
                : unit.base
            rebuilt.append(baseChar)
            if unit.isDStroke, let trigger = unit.dStrokeTrigger {
                rebuilt.append(trigger)
            }
            if unit.modifier != .none, let trigger = unit.modifierTrigger {
                rebuilt.append(trigger)
            }
        }
        if currentTone != .none, let toneTrigger = lastToneTrigger {
            rebuilt.append(toneTrigger)
        }
        rawChars = rebuilt
    }

    public func processBackspace() {
        // If current word is empty, step back through trailing boundaries into previous word
        if units.isEmpty && rawChars.isEmpty {
            guard !history.isEmpty else { return }
            history[history.count - 1].trailingBoundaries -= 1
            if history[history.count - 1].trailingBoundaries <= 0 {
                let snap = history.removeLast()
                units = snap.units
                rawChars = snap.rawChars
                isNonVietnamese = snap.isNonVietnamese
                currentTone = snap.currentTone
                displayedWord = snap.displayedWord
                lastToneTrigger = snap.lastToneTrigger
                lastModifierUndoKey = snap.lastModifierUndoKey
            }
            return
        }

        if isNonVietnamese {
            if !rawChars.isEmpty {
                rawChars.removeLast()
            }
            if rawChars.isEmpty {
                clearCurrentWord()
            } else {
                displayedWord = String(rawChars)
                restoreVietnameseStateIfPossible()
            }
            return
        }

        guard !units.isEmpty else {
            clearCurrentWord()
            return
        }
        units.removeLast()
        lastModifierUndoKey = nil
        if vowelIndices().isEmpty {
            currentTone = .none
            lastToneTrigger = nil
        }
        rebuildRawCharsFromState()
        displayedWord = renderWord()
    }

    /// After Backspace in a word that had fallen back to literal text (e.g. "cái" + "s" -> "cais",
    /// then Backspace -> "cai"), re-derive the Vietnamese state from the text still on screen so the
    /// next tone/modifier key applies again ("cai" + "s" -> "cái") instead of staying literal.
    /// Only adopted when replaying the keystrokes reproduces exactly the on-screen text, so the
    /// engine never goes out of sync with what the user sees.
    private func restoreVietnameseStateIfPossible() {
        let onScreen = displayedWord
        guard let keystrokes = Self.telexKeystrokes(for: onScreen) else { return }
        let saved = (units, rawChars, isNonVietnamese, currentTone, displayedWord, lastToneTrigger, lastModifierUndoKey)
        let savedMethod = inputMethod

        // Units are input-method agnostic; replay with Telex keys derived from the on-screen text.
        inputMethod = .telex
        clearCurrentWord()
        for ch in keystrokes {
            _ = processCharacter(ch)
        }
        inputMethod = savedMethod

        if isNonVietnamese || displayedWord != onScreen {
            (units, rawChars, isNonVietnamese, currentTone, displayedWord, lastToneTrigger, lastModifierUndoKey) = saved
        }
    }

    /// Turns on-screen text (e.g. "viêt", "đươc") into Telex keystrokes ("vieet", "dduwowc"),
    /// with any tone key appended at the end. Returns nil for text it cannot express.
    private static func telexKeystrokes(for text: String) -> String? {
        var keys = ""
        var toneKey: Character?
        for scalar in text.decomposedStringWithCanonicalMapping.unicodeScalars {
            switch scalar.value {
            case 0x0301: toneKey = "s"
            case 0x0300: toneKey = "f"
            case 0x0309: toneKey = "r"
            case 0x0303: toneKey = "x"
            case 0x0323: toneKey = "j"
            case 0x0302: // circumflex: â ê ô -> aa ee oo
                guard let base = keys.last else { return nil }
                keys.append(base)
            case 0x0306, 0x031B: // breve (ă) / horn (ơ ư) -> w
                keys.append("w")
            case 0x0111: keys += "dd"
            case 0x0110: keys += "DD"
            default:
                guard scalar.isASCII, CharacterSet.alphanumerics.contains(scalar) else { return nil }
                keys.unicodeScalars.append(scalar)
            }
        }
        if let toneKey { keys.append(toneKey) }
        return keys
    }

    /// Processes a single character typed by the user.
    /// Returns `.passThrough` when the original key event should pass through unmodified.
    public func processCharacter(_ ch: Character) -> EngineResult {
        let lower = Character(String(ch).lowercased())

        // Handle input-method-specific modifier & tone keys before boundary check
        // (needed for VIQR punctuation triggers like '.', '?', "'", '`', '~', '^', '+', '(')
        if !isNonVietnamese && !units.isEmpty && isCurrentBufferValidVietnamese() {
            let savedUnits = units
            let savedTone = currentTone
            let savedDisplayed = displayedWord
            let savedLastTone = lastToneTrigger
            let savedLastModUndo = lastModifierUndoKey

            lastTransformWasUndo = false
            if let result = tryApplyTransform(rawChar: ch, lowerChar: lower) {
                rawChars.append(ch)
                if !isCurrentBufferValidVietnamese() {
                    if lastTransformWasUndo || units.count > savedUnits.count {
                        // Double-key undo produced a non-Vietnamese word (e.g. "té" + "s" -> "tes", "ư" + "w" -> "w").
                        // Keep the undone output instead of restoring the consumed trigger key ("tess").
                        isNonVietnamese = true
                        rawChars = Array(displayedWord)
                        return result
                    }
                    // Transform resulted in an invalid Vietnamese syllable (e.g. "contr" -> "cỏnt")
                    // Restore to literal keystrokes and mark word as non-Vietnamese.
                    units = savedUnits
                    currentTone = savedTone
                    lastToneTrigger = savedLastTone
                    lastModifierUndoKey = savedLastModUndo
                    isNonVietnamese = true
                    let rawString = String(rawChars)
                    displayedWord = rawString
                    let diff = diffResult(from: savedDisplayed, to: rawString)
                    if diff.backspaceCount == 0 && diff.replacementText == String(ch) {
                        return .passThrough
                    }
                    return diff
                }
                return result
            }
        }

        // Word boundary (space, punctuation, enter, tab, etc.)
        if isWordBoundary(ch) {
            let macroResult = tryExpandMacro(boundary: ch)
            if macroResult.didTransform {
                reset()
            } else {
                pushHistoryOnBoundary()
            }
            return macroResult
        }

        // Otherwise append literal ASCII letter or digit
        guard lower.isASCII && (lower.isLetter || lower.isNumber) else {
            reset()
            return .passThrough
        }

        rawChars.append(ch)

        if isNonVietnamese {
            displayedWord.append(ch)
            return .passThrough
        }

        // Special Telex/Mixed case: standalone 'w' at word start or after consonant -> 'ư'
        if (inputMethod == .telex || inputMethod == .mixed) && lower == "w" && lastModifierUndoKey != "w" {
            let hasVowel = units.contains { VietnameseTables.isVowel($0.base) }
            if !hasVowel {
                let previous = displayedWord
                units.append(CharUnit(base: "u", isUppercase: ch.isUppercase, modifier: .horn, isStandaloneW: true))
                if isCurrentBufferValidVietnamese() {
                    let next = renderWord()
                    displayedWord = next
                    return diffResult(from: previous, to: next)
                } else {
                    units.removeLast()
                    isNonVietnamese = true
                    displayedWord = String(rawChars)
                    return .passThrough
                }
            }
        }

        lastToneTrigger = nil
        lastModifierUndoKey = nil
        let previous = displayedWord
        units.append(CharUnit(base: lower, isUppercase: ch.isUppercase))
        updateUoHornIfNeeded()

        if !isCurrentBufferValidVietnamese() {
            isNonVietnamese = true
            let rawString = String(rawChars)
            displayedWord = rawString
            let diff = diffResult(from: previous, to: rawString)
            if diff.backspaceCount == 0 && diff.replacementText == String(ch) {
                return .passThrough
            }
            return diff
        }

        let next = renderWord()
        displayedWord = next

        let diff = diffResult(from: previous, to: next)
        if diff.backspaceCount == 0 && diff.replacementText == String(ch) {
            return .passThrough
        }
        return diff
    }

    private func isCurrentBufferValidVietnamese() -> Bool {
        VietnameseValidator.isValidSyllable(
            bases: units.map(\.base),
            modifiers: units.map(\.modifier),
            isDStrokes: units.map(\.isDStroke),
            tone: currentTone
        )
    }

    /// Convenience helper for testing whole strings.
    public func processString(_ input: String) -> String {
        reset()
        var output = ""
        for ch in input {
            let res = processCharacter(ch)
            if !res.didTransform {
                output.append(ch)
            } else {
                if res.backspaceCount > 0 {
                    let drop = min(res.backspaceCount, output.count)
                    output.removeLast(drop)
                }
                output.append(res.replacementText)
            }
        }
        return output
    }

    // MARK: - Transform Logic

    private func tryApplyTransform(rawChar: Character, lowerChar: Character) -> EngineResult? {
        switch inputMethod {
        case .telex, .simpleTelex:
            return tryTelexTransform(rawChar: rawChar, lowerChar: lowerChar)
        case .vni:
            return tryVNITransform(rawChar: rawChar, lowerChar: lowerChar)
        case .viqr:
            return tryVIQRTransform(rawChar: rawChar, lowerChar: lowerChar)
        case .mixed:
            return tryTelexTransform(rawChar: rawChar, lowerChar: lowerChar)
                ?? tryVNITransform(rawChar: rawChar, lowerChar: lowerChar)
        case .custom:
            return tryCustomTransform(rawChar: rawChar, lowerChar: lowerChar)
        }
    }

    private func tryVIQRTransform(rawChar: Character, lowerChar: Character) -> EngineResult? {
        // 1. VIQR tone keys: ' (acute), ` (grave), ? (hook), ~ (tilde), . (dot), 0 (remove)
        if let tone = viqrTone(for: lowerChar), !vowelIndices().isEmpty {
            let previous = displayedWord
            if tone == Tone.none {
                guard currentTone != .none else { return nil }
                currentTone = .none
                lastToneTrigger = nil
            } else if currentTone == tone && lastToneTrigger == lowerChar {
                currentTone = .none
                lastToneTrigger = nil
                units.append(CharUnit(base: lowerChar, isUppercase: rawChar.isUppercase))
            } else {
                currentTone = tone
                lastToneTrigger = lowerChar
            }
            let next = renderWord()
            displayedWord = next
            return diffResult(from: previous, to: next)
        }

        // 2. ^ -> circumflex (a, e, o)
        if lowerChar == "^", let idx = units.lastIndex(where: { $0.base == "a" || $0.base == "e" || $0.base == "o" }) {
            let previous = displayedWord
            if units[idx].modifier == .circumflex {
                units[idx].modifier = .none
                units.append(CharUnit(base: "^", isUppercase: false))
            } else {
                units[idx].modifier = .circumflex
            }
            let next = renderWord()
            displayedWord = next
            return diffResult(from: previous, to: next)
        }

        // 3. + or * -> horn (o, u, uo)
        if (lowerChar == "+" || lowerChar == "*"), applyHornOnlyWithKey(lowerChar) {
            let previous = displayedWord
            let next = renderWord()
            displayedWord = next
            return diffResult(from: previous, to: next)
        }

        // 4. ( -> breve (a)
        if lowerChar == "(", let idx = units.lastIndex(where: { $0.base == "a" }) {
            let previous = displayedWord
            if units[idx].modifier == .breve {
                units[idx].modifier = .none
                units.append(CharUnit(base: "(", isUppercase: false))
            } else {
                units[idx].modifier = .breve
            }
            let next = renderWord()
            displayedWord = next
            return diffResult(from: previous, to: next)
        }

        // 5. dd -> đ
        if lowerChar == "d", let idx = units.lastIndex(where: { $0.base == "d" }) {
            let previous = displayedWord
            if units[idx].isDStroke {
                units[idx].isDStroke = false
                units.append(CharUnit(base: "d", isUppercase: rawChar.isUppercase))
            } else {
                units[idx].isDStroke = true
            }
            let next = renderWord()
            displayedWord = next
            return diffResult(from: previous, to: next)
        }

        return nil
    }

    private func tryCustomTransform(rawChar: Character, lowerChar: Character) -> EngineResult? {
        let keyStr = String(lowerChar)
        let toneMap: [(String, Tone)] = [
            (customMapping.acute.lowercased(), .acute),
            (customMapping.grave.lowercased(), .grave),
            (customMapping.hook.lowercased(), .hook),
            (customMapping.tilde.lowercased(), .tilde),
            (customMapping.dot.lowercased(), .dot),
            (customMapping.removeTone.lowercased(), .none)
        ]

        if let (_, tone) = toneMap.first(where: { !$0.0.isEmpty && $0.0 == keyStr }), !vowelIndices().isEmpty {
            let previous = displayedWord
            if tone == Tone.none {
                guard currentTone != .none else { return nil }
                currentTone = .none
                lastToneTrigger = nil
            } else if currentTone == tone && lastToneTrigger == lowerChar {
                currentTone = .none
                lastToneTrigger = nil
                units.append(CharUnit(base: lowerChar, isUppercase: rawChar.isUppercase))
            } else {
                currentTone = tone
                lastToneTrigger = lowerChar
            }
            let next = renderWord()
            displayedWord = next
            return diffResult(from: previous, to: next)
        }

        if !customMapping.circumflex.isEmpty && customMapping.circumflex.lowercased() == keyStr,
           let idx = units.lastIndex(where: { $0.base == "a" || $0.base == "e" || $0.base == "o" }) {
            let previous = displayedWord
            if units[idx].modifier == .circumflex {
                units[idx].modifier = .none
                units.append(CharUnit(base: lowerChar, isUppercase: rawChar.isUppercase))
            } else {
                units[idx].modifier = .circumflex
            }
            let next = renderWord()
            displayedWord = next
            return diffResult(from: previous, to: next)
        }

        if !customMapping.horn.isEmpty && customMapping.horn.lowercased() == keyStr,
           applyHornOnlyWithKey(lowerChar) {
            let previous = displayedWord
            let next = renderWord()
            displayedWord = next
            return diffResult(from: previous, to: next)
        }

        if !customMapping.breve.isEmpty && customMapping.breve.lowercased() == keyStr,
           let idx = units.lastIndex(where: { $0.base == "a" }) {
            let previous = displayedWord
            if units[idx].modifier == .breve {
                units[idx].modifier = .none
                units.append(CharUnit(base: lowerChar, isUppercase: rawChar.isUppercase))
            } else {
                units[idx].modifier = .breve
            }
            let next = renderWord()
            displayedWord = next
            return diffResult(from: previous, to: next)
        }

        if !customMapping.dStroke.isEmpty && customMapping.dStroke.lowercased() == keyStr,
           let idx = units.lastIndex(where: { $0.base == "d" }) {
            let previous = displayedWord
            if units[idx].isDStroke {
                units[idx].isDStroke = false
                units.append(CharUnit(base: lowerChar, isUppercase: rawChar.isUppercase))
            } else {
                units[idx].isDStroke = true
            }
            let next = renderWord()
            displayedWord = next
            return diffResult(from: previous, to: next)
        }

        return nil
    }

    private func applyHornOnlyWithKey(_ triggerKey: Character) -> Bool {
        if applyUoHorn() {
            return true
        }
        if let idx = units.lastIndex(where: { $0.base == "o" || $0.base == "u" }) {
            if units[idx].modifier == .horn {
                units[idx].modifier = .none
                units.append(CharUnit(base: triggerKey, isUppercase: false))
            } else {
                units[idx].modifier = .horn
            }
            return true
        }
        return false
    }

    private func viqrTone(for lower: Character) -> Tone? {
        switch lower {
        case "'": return .acute
        case "`": return .grave
        case "?": return .hook
        case "~": return .tilde
        case ".": return .dot
        case "0": return Tone.none
        default: return nil
        }
    }

    private func tryTelexTransform(rawChar: Character, lowerChar: Character) -> EngineResult? {
        // 1. Tone keys: s, f, r, x, j, z
        if let tone = telexTone(for: lowerChar) {
            if !vowelIndices().isEmpty {
                let previous = displayedWord
                if tone == .none {
                    if currentTone != .none {
                        currentTone = .none
                        lastToneTrigger = nil
                        let next = renderWord()
                        displayedWord = next
                        return diffResult(from: previous, to: next)
                    }
                    return nil
                }

                // Double-press same tone key -> undo tone and append literal key
                if currentTone == tone && lastToneTrigger == lowerChar {
                    currentTone = .none
                    lastToneTrigger = nil
                    units.append(CharUnit(base: lowerChar, isUppercase: rawChar.isUppercase))
                    let next = renderWord()
                    displayedWord = next
                    return diffResult(from: previous, to: next)
                }

                currentTone = tone
                lastToneTrigger = lowerChar
                let next = renderWord()
                displayedWord = next
                return diffResult(from: previous, to: next)
            }
        }

        // 2. dd -> đ (and đ + d -> dd)
        if lowerChar == "d" {
            if let idx = units.lastIndex(where: { $0.base == "d" }) {
                let previous = displayedWord
                if units[idx].isDStroke {
                    units[idx].isDStroke = false
                    units[idx].dStrokeTrigger = nil
                    units.append(CharUnit(base: "d", isUppercase: rawChar.isUppercase))
                    lastModifierUndoKey = "d"
                } else if lastModifierUndoKey != "d" {
                    units[idx].isDStroke = true
                    units[idx].dStrokeTrigger = lowerChar
                } else {
                    return nil
                }
                let next = renderWord()
                displayedWord = next
                return diffResult(from: previous, to: next)
            }
        }

        // 3. Circumflex: aa -> â, ee -> ê, oo -> ô (and double-key undo)
        if lowerChar == "a" || lowerChar == "e" || lowerChar == "o" {
            if let idx = units.lastIndex(where: { $0.base == lowerChar }) {
                let previous = displayedWord
                if units[idx].modifier == .circumflex {
                    units[idx].modifier = .none
                    units[idx].modifierTrigger = nil
                    units.append(CharUnit(base: lowerChar, isUppercase: rawChar.isUppercase))
                    lastModifierUndoKey = lowerChar
                    let next = renderWord()
                    displayedWord = next
                    return diffResult(from: previous, to: next)
                } else if units[idx].modifier == .none && lastModifierUndoKey != lowerChar {
                    units[idx].modifier = .circumflex
                    units[idx].modifierTrigger = lowerChar
                    // Don't hijack an earlier vowel (e.g. "oa" + "o" -> "ôa", "oe" + "o" -> "ôe")
                    // when it forms an invalid syllable; let literal "oao" / "oeo" pass through.
                    if idx < units.count - 1 && !isCurrentBufferValidVietnamese() {
                        units[idx].modifier = .none
                        units[idx].modifierTrigger = nil
                        return nil
                    }
                    let next = renderWord()
                    displayedWord = next
                    return diffResult(from: previous, to: next)
                }
            }
        }

        // 4. Breve / Horn with 'w': aw -> ă, ow -> ơ, uw -> ư, uow -> ươ
        if lowerChar == "w" {
            if lastModifierUndoKey != "w" && applyHornOrBreve() {
                let previous = displayedWord
                let next = renderWord()
                displayedWord = next
                return diffResult(from: previous, to: next)
            }

            // If no new vowel could take horn/breve, check if we should undo an existing one
            if let idx = units.lastIndex(where: { $0.modifier == .breve || $0.modifier == .horn }),
               idx == units.count - 1 || units.last?.base == "u" || units.last?.base == "o" || units.last?.base == "a" {
                let previous = displayedWord
                lastTransformWasUndo = true
                if idx == units.count - 1 && units[idx].isStandaloneW {
                    // Undo standalone 'w' -> 'ư' back to literal 'w'
                    units.remove(at: idx)
                } else {
                    for i in units.indices where units[i].modifier == .breve || units[i].modifier == .horn {
                        units[i].modifier = .none
                        units[i].modifierTrigger = nil
                    }
                }
                units.append(CharUnit(base: "w", isUppercase: rawChar.isUppercase))
                lastModifierUndoKey = "w"
                let next = renderWord()
                displayedWord = next
                return diffResult(from: previous, to: next)
            }
        }

        return nil
    }

    private func tryVNITransform(rawChar: Character, lowerChar: Character) -> EngineResult? {
        // 1. Tone digits: 1-5, 0 to remove
        if let tone = vniTone(for: lowerChar), !vowelIndices().isEmpty {
            let previous = displayedWord
            if tone == .none {
                guard currentTone != .none else { return nil }
                currentTone = .none
                lastToneTrigger = nil
            } else if currentTone == tone && lastToneTrigger == lowerChar {
                currentTone = .none
                lastToneTrigger = nil
                units.append(CharUnit(base: lowerChar, isUppercase: rawChar.isUppercase))
            } else {
                currentTone = tone
                lastToneTrigger = lowerChar
            }
            let next = renderWord()
            displayedWord = next
            return diffResult(from: previous, to: next)
        }

        // 2. 6 -> circumflex (a, e, o)
        if lowerChar == "6" {
            if let idx = units.lastIndex(where: { $0.base == "a" || $0.base == "e" || $0.base == "o" }) {
                let previous = displayedWord
                if units[idx].modifier == .circumflex {
                    units[idx].modifier = .none
                    units.append(CharUnit(base: "6", isUppercase: false))
                } else {
                    units[idx].modifier = .circumflex
                }
                let next = renderWord()
                displayedWord = next
                return diffResult(from: previous, to: next)
            }
        }

        // 3. 7 -> horn (o, u)
        if lowerChar == "7" {
            if applyHornOnly() {
                let previous = displayedWord
                let next = renderWord()
                displayedWord = next
                return diffResult(from: previous, to: next)
            }
        }

        // 4. 8 -> breve (a)
        if lowerChar == "8" {
            if let idx = units.lastIndex(where: { $0.base == "a" }) {
                let previous = displayedWord
                if units[idx].modifier == .breve {
                    units[idx].modifier = .none
                    units.append(CharUnit(base: "8", isUppercase: false))
                } else {
                    units[idx].modifier = .breve
                }
                let next = renderWord()
                displayedWord = next
                return diffResult(from: previous, to: next)
            }
        }

        // 5. 9 -> d stroke (đ)
        if lowerChar == "9" {
            if let idx = units.lastIndex(where: { $0.base == "d" }) {
                let previous = displayedWord
                if units[idx].isDStroke {
                    units[idx].isDStroke = false
                    units.append(CharUnit(base: "9", isUppercase: false))
                } else {
                    units[idx].isDStroke = true
                }
                let next = renderWord()
                displayedWord = next
                return diffResult(from: previous, to: next)
            }
        }

        return nil
    }

    private func applyHornOrBreve() -> Bool {
        // Check for "uo" sequence -> apply horn appropriately
        if applyUoHorn(triggerKey: "w") {
            return true
        }
        // Check for "ua" sequence (not after 'q') -> "ưa" (e.g. chuaw -> chưa, cuawr -> cửa)
        if units.count >= 2 {
            for i in 0..<(units.count - 1) {
                if units[i].base == "u" && units[i + 1].base == "a" && units[i].modifier == .none {
                    let isQuOnset = (i == 1 && units[0].base == "q")
                    if !isQuOnset {
                        units[i].modifier = .horn
                        units[i].modifierTrigger = "w"
                        return true
                    }
                }
            }
        }
        if let idx = units.lastIndex(where: { $0.base == "a" || $0.base == "o" || $0.base == "u" }),
           units[idx].modifier == .none {
            switch units[idx].base {
            case "a":
                units[idx].modifier = .breve
                units[idx].modifierTrigger = "w"
                return true
            case "o", "u":
                units[idx].modifier = .horn
                units[idx].modifierTrigger = "w"
                return true
            default:
                return false
            }
        }
        return false
    }

    private func applyHornOnly() -> Bool {
        if applyUoHorn(triggerKey: "7") {
            return true
        }
        if let idx = units.lastIndex(where: { $0.base == "o" || $0.base == "u" }) {
            if units[idx].modifier == .horn {
                units[idx].modifier = .none
                units[idx].modifierTrigger = nil
                units.append(CharUnit(base: "7", isUppercase: false))
            } else {
                units[idx].modifier = .horn
                units[idx].modifierTrigger = "7"
            }
            return true
        }
        return false
    }

    private func applyUoHorn(triggerKey: Character = "w") -> Bool {
        guard units.count >= 2 else { return false }
        for i in 0..<(units.count - 1) {
            if units[i].base == "u" && units[i + 1].base == "o" && units[i + 1].modifier == .none {
                let hasCoda = (i + 2) < units.count
                units[i].modifier = hasCoda ? .horn : .none
                units[i + 1].modifier = .horn
                units[i + 1].modifierTrigger = triggerKey
                return true
            }
        }
        return false
    }

    /// When user types a coda or trailing vowel after `uơ` or `ưo` (e.g. `duow` + `ng`, `dduw` + `oc`),
    /// promote to `ươ` -> `đương`, `được`.
    private func updateUoHornIfNeeded() {
        guard units.count >= 3 else { return }
        for i in 0..<(units.count - 2) {
            if units[i].base == "u" && units[i + 1].base == "o" {
                if units[i + 1].modifier == .horn {
                    units[i].modifier = .horn
                } else if units[i].modifier == .horn && units[i + 1].modifier == .none {
                    units[i + 1].modifier = .horn
                }
            }
        }
    }

    // MARK: - Rendering & Tone Placement

    private func renderWord() -> String {
        let toneIdx = toneTargetIndex()
        var result = ""
        for (i, unit) in units.enumerated() {
            let tone = (i == toneIdx) ? currentTone : .none
            let mapped = EncodingConverter.convertCharacter(
                base: unit.base,
                modifier: unit.modifier,
                tone: tone,
                isUppercase: unit.isUppercase,
                isDStroke: unit.isDStroke,
                encoding: characterEncoding
            )
            result.append(mapped)
        }
        return result
    }

    private func vowelIndices() -> [Int] {
        var indices: [Int] = []
        for (i, unit) in units.enumerated() where VietnameseTables.isVowel(unit.base) {
            indices.append(i)
        }
        guard !indices.isEmpty else { return [] }

        // Handle "qu" onset: exclude 'u' if followed by another vowel
        if indices.first == 1 && units[0].base == "q" && units[1].base == "u" && indices.count > 1 {
            indices.removeFirst()
        }

        // Handle "gi" onset: exclude 'i' if followed by another vowel
        if indices.first == 1 && units[0].base == "g" && units[1].base == "i" && indices.count > 1 {
            indices.removeFirst()
        }

        return indices
    }

    private func toneTargetIndex() -> Int? {
        guard currentTone != .none else { return nil }
        let vIndices = vowelIndices()
        guard !vIndices.isEmpty else { return nil }

        // 1. Prefer vowel with modifier; for "ươ", prefer 'ơ' (the last modified vowel)
        let modified = vIndices.filter { units[$0].modifier != .none }
        if let lastModified = modified.last {
            return lastModified
        }

        // 2. Single vowel
        if vIndices.count == 1 {
            return vIndices[0]
        }

        // 3. Two vowels
        if vIndices.count == 2 {
            let first = vIndices[0]
            let second = vIndices[1]
            let hasCoda = second < units.count - 1
            if hasCoda {
                return second
            }
            let pair = "\(units[first].base)\(units[second].base)"
            if pair == "oa" || pair == "oe" || pair == "uy" {
                return toneStyle == .modern ? first : second
            }
            return first
        }

        // 4. Three or more vowels -> middle vowel
        return vIndices[1]
    }

    // MARK: - Macros & Helpers

    private func tryExpandMacro(boundary: Character) -> EngineResult {
        guard macrosEnabled, !displayedWord.isEmpty else { return .passThrough }
        // Match against raw typed base characters or displayed word
        let rawWord = String(units.map { $0.isUppercase ? Character(String($0.base).uppercased()) : $0.base })
        if let match = macros.first(where: { $0.trigger == rawWord || $0.trigger == displayedWord }) {
            return EngineResult(
                backspaceCount: displayedWord.count,
                replacementText: match.replacement + String(boundary),
                didTransform: true
            )
        }
        return .passThrough
    }

    private func diffResult(from old: String, to new: String) -> EngineResult {
        let oldChars = Array(old)
        let newChars = Array(new)
        var prefixLen = 0
        while prefixLen < oldChars.count && prefixLen < newChars.count && oldChars[prefixLen] == newChars[prefixLen] {
            prefixLen += 1
        }
        let backspaces = oldChars.count - prefixLen
        let replacement = String(newChars.dropFirst(prefixLen))
        return EngineResult(
            backspaceCount: backspaces,
            replacementText: replacement,
            didTransform: true
        )
    }

    private func isWordBoundary(_ ch: Character) -> Bool {
        ch.isWhitespace || ch.isNewline || ch.isPunctuation
    }

    private func telexTone(for lower: Character) -> Tone? {
        switch lower {
        case "s": return .acute
        case "f": return .grave
        case "r": return .hook
        case "x": return .tilde
        case "j": return .dot
        case "z": return Tone.none
        default: return nil
        }
    }

    private func vniTone(for lower: Character) -> Tone? {
        switch lower {
        case "1": return .acute
        case "2": return .grave
        case "3": return .hook
        case "4": return .tilde
        case "5": return .dot
        case "0": return Tone.none
        default: return nil
        }
    }
}
