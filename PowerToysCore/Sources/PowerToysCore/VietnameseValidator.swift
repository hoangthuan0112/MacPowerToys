import Foundation

/// Validates whether a sequence of base characters + modifiers + tone
/// can be a valid Vietnamese syllable (or valid in-progress prefix).
enum VietnameseValidator {
    private static let validOnsets: Set<String> = [
        "", "b", "c", "ch", "d", "g", "gh", "gi", "h", "k", "kh",
        "l", "m", "n", "ng", "ngh", "nh", "p", "ph", "q", "qu", "r",
        "s", "t", "th", "tr", "v", "x"
    ]

    private static let validCodas: Set<String> = [
        "", "c", "ch", "m", "n", "ng", "nh", "p", "t"
    ]

    private static let sharpCodas: Set<String> = ["c", "ch", "p", "t"]

    private static let validVowels: Set<String> = [
        // 1 vowel
        "a", "ă", "â", "e", "ê", "i", "o", "ô", "ơ", "u", "ư", "y",
        // 2 vowels
        "ai", "ao", "au", "ay", "âu", "ây",
        "eo", "êu",
        "ia", "iê", "iu",
        "oa", "oă", "oe", "oi", "ôi", "ơi",
        "ua", "uă", "uâ", "ue", "uê", "ui", "uo", "uô", "uơ", "uy",
        "ưa", "ưi", "ươ", "ưu",
        "yê",
        // 3 vowels
        "iêu", "oai", "oao", "oay", "oeo",
        "uai", "uao", "uay", "uây", "uya", "uyê", "uyu",
        "uôi", "ươi", "ươu", "yêu",
        // In-progress triggers before modifier/complete vowel
        "ie", "ye", "uê", "ưo",
        "ieu", "yeu", "uoi", "uou", "uye"
    ]

    /// Vowels that can be followed by a consonant coda (like toán, tiên, đường, quăn).
    private static let vowelsAllowingCoda: Set<String> = [
        "a", "ă", "â", "e", "ê", "i", "o", "ô", "ơ", "u", "ư", "y",
        "iê", "ie", "oa", "oă", "oe", "ua", "uă", "uâ", "ue", "uê", "uô", "uo", "uy", "uye", "uyê", "ươ", "yê", "ye"
    ]

    static func isValidSyllable(
        bases: [Character],
        modifiers: [VowelModifier],
        isDStrokes: [Bool],
        tone: Tone
    ) -> Bool {
        guard !bases.isEmpty else { return true }

        // 1. Find contiguous vowel span, handling "qu" and "gi" onsets
        var firstVowelIdx: Int?
        var lastVowelIdx: Int?

        for i in bases.indices {
            if VietnameseTables.isVowel(bases[i]) {
                // Skip 'u' in "qu" if followed by another vowel
                if i == 1 && bases[0] == "q" && bases[1] == "u" && bases.count > 2 && VietnameseTables.isVowel(bases[2]) {
                    continue
                }
                // Skip 'i' in "gi" if followed by another vowel
                if i == 1 && bases[0] == "g" && bases[1] == "i" && bases.count > 2 && VietnameseTables.isVowel(bases[2]) {
                    continue
                }
                if firstVowelIdx == nil {
                    firstVowelIdx = i
                }
                lastVowelIdx = i
            }
        }

        // If no vowel yet, check if onset prefix is valid
        guard let vStart = firstVowelIdx, let vEnd = lastVowelIdx else {
            let onset = String(bases)
            if isDStrokes.contains(true) && onset != "d" { return false }
            return validOnsets.contains(onset)
        }

        // Ensure all characters between vStart and vEnd are vowels (no consonant in the middle)
        for i in vStart...vEnd {
            if !VietnameseTables.isVowel(bases[i]) {
                return false
            }
        }

        // 2. Validate onset
        let onset = String(bases[0..<vStart])
        if !validOnsets.contains(onset) {
            return false
        }
        // 'đ' only valid when onset is 'd'
        for i in 0..<vStart where isDStrokes[i] {
            if onset != "d" { return false }
        }
        for i in vStart..<bases.count where isDStrokes[i] {
            return false
        }

        // 3. Validate vowel cluster
        var vowelStr = ""
        for i in vStart...vEnd {
            let ch = VietnameseTables.character(
                base: bases[i],
                modifier: modifiers[i],
                tone: .none,
                isUppercase: false,
                isDStroke: false
            )
            vowelStr.append(ch)
        }
        if !validVowels.contains(vowelStr) {
            return false
        }

        // 4. Validate coda
        let coda = String(bases[(vEnd + 1)..<bases.count])
        if !validCodas.contains(coda) {
            return false
        }
        if !coda.isEmpty && !vowelsAllowingCoda.contains(vowelStr) {
            return false
        }

        // 5. Sharp codas (c, ch, p, t) only allow acute (sắc), dot (nặng), or none
        if sharpCodas.contains(coda) {
            if tone != .none && tone != .acute && tone != .dot {
                return false
            }
        }

        return true
    }
}
