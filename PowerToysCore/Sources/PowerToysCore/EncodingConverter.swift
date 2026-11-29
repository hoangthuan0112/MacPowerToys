import Foundation

/// Converts a single Vietnamese character (base, modifier, tone, case, d-stroke)
/// into the target output encoding.
enum EncodingConverter {
    static func convertCharacter(
        base: Character,
        modifier: VowelModifier,
        tone: Tone,
        isUppercase: Bool,
        isDStroke: Bool,
        encoding: CharacterEncoding
    ) -> String {
        let nfc = VietnameseTables.character(
            base: base,
            modifier: modifier,
            tone: tone,
            isUppercase: isUppercase,
            isDStroke: isDStroke
        )

        switch encoding {
        case .unicode:
            return String(nfc)

        case .unicodeNFD:
            return String(nfc).decomposedStringWithCanonicalMapping

        case .cp1258:
            // CP1258 uses precomposed base+modifier (â, ă, ê, ô, ơ, ư, đ) + separate combining tone mark
            let baseChar = VietnameseTables.character(
                base: base,
                modifier: modifier,
                tone: .none,
                isUppercase: isUppercase,
                isDStroke: isDStroke
            )
            return String(baseChar) + combiningTone(tone)

        case .viqr:
            return viqrString(
                base: base,
                modifier: modifier,
                tone: tone,
                isUppercase: isUppercase,
                isDStroke: isDStroke
            )

        case .vniWindows:
            return vniWindowsMap[nfc] ?? String(nfc)

        case .tcvn3:
            return tcvn3Map[nfc] ?? String(nfc)
        }
    }

    private static func combiningTone(_ tone: Tone) -> String {
        switch tone {
        case .none: return ""
        case .acute: return "\u{0301}"
        case .grave: return "\u{0300}"
        case .hook: return "\u{0309}"
        case .tilde: return "\u{0303}"
        case .dot: return "\u{0323}"
        }
    }

    private static func viqrString(
        base: Character,
        modifier: VowelModifier,
        tone: Tone,
        isUppercase: Bool,
        isDStroke: Bool
    ) -> String {
        if base == "d" && isDStroke {
            return isUppercase ? "DD" : "dd"
        }
        let letter = isUppercase ? String(base).uppercased() : String(base)
        let modSuffix: String
        switch modifier {
        case .none: modSuffix = ""
        case .circumflex: modSuffix = "^"
        case .breve: modSuffix = "("
        case .horn: modSuffix = "+"
        }
        let toneSuffix: String
        switch tone {
        case .none: toneSuffix = ""
        case .acute: toneSuffix = "'"
        case .grave: toneSuffix = "`"
        case .hook: toneSuffix = "?"
        case .tilde: toneSuffix = "~"
        case .dot: toneSuffix = "."
        }
        return letter + modSuffix + toneSuffix
    }

    // Standard VNI Windows (multi-byte Latin-1/Windows-1252 representation)
    private static let vniWindowsMap: [Character: String] = [
        "á": "aù", "à": "aø", "ả": "aû", "ã": "aõ", "ạ": "aï",
        "Á": "AÙ", "À": "AØ", "Ả": "AÛ", "Ã": "AÕ", "Ạ": "AÏ",
        "â": "aâ", "ấ": "aá", "ầ": "aà", "ẩ": "aå", "ẫ": "aã", "ậ": "aä",
        "Â": "AÂ", "Ấ": "AÁ", "Ầ": "AÀ", "Ẩ": "AÅ", "Ẫ": "AÃ", "Ậ": "AÄ",
        "ă": "aê", "ắ": "aé", "ằ": "aè", "ẳ": "aú", "ẵ": "aü", "ặ": "aë",
        "Ă": "AÊ", "Ắ": "AÉ", "Ằ": "AÈ", "Ẳ": "AÚ", "Ẵ": "AÜ", "Ặ": "AË",
        "é": "eù", "è": "eø", "ẻ": "eû", "ẽ": "eõ", "ẹ": "eï",
        "É": "EÙ", "È": "EØ", "Ẻ": "EÛ", "Ẽ": "EÕ", "Ẹ": "EÏ",
        "ê": "eâ", "ế": "eá", "ề": "eà", "ể": "eå", "ễ": "eã", "ệ": "eä",
        "Ê": "EÂ", "Ế": "EÁ", "Ề": "EÀ", "Ể": "EÅ", "Ễ": "EÃ", "Ệ": "EÄ",
        "í": "í", "ì": "ì", "ỉ": "æ", "ĩ": "ó", "ị": "ò",
        "Í": "Í", "Ì": "Ì", "Ỉ": "Æ", "Ĩ": "Ó", "Ị": "Ò",
        "ó": "où", "ò": "oø", "ỏ": "oû", "õ": "oõ", "ọ": "oï",
        "Ó": "OÙ", "Ò": "OØ", "Ỏ": "OÛ", "Õ": "OÕ", "Ọ": "OÏ",
        "ô": "oâ", "ố": "oá", "ồ": "oà", "ổ": "oå", "ỗ": "oã", "ộ": "oä",
        "Ô": "OÂ", "Ố": "OÁ", "Ồ": "OÀ", "Ổ": "OÅ", "Ỗ": "OÃ", "Ộ": "OÄ",
        "ơ": "ô", "ớ": "ôù", "ờ": "ôø", "ở": "ôû", "ỡ": "ôõ", "ợ": "ôï",
        "Ơ": "Ô", "Ớ": "ÔÙ", "Ờ": "ÔØ", "Ở": "ÔÛ", "Ỡ": "ÔÕ", "Ợ": "ÔÏ",
        "ú": "uù", "ù": "uø", "ủ": "uû", "ũ": "uõ", "ụ": "uï",
        "Ú": "UÙ", "Ù": "UØ", "Ủ": "UÛ", "Ũ": "UÕ", "Ụ": "UÏ",
        "ư": "ö", "ứ": "öù", "ừ": "öø", "ử": "öû", "ữ": "öõ", "ự": "öï",
        "Ư": "Ö", "Ứ": "ÖÙ", "Ừ": "ÖØ", "Ử": "ÖÛ", "Ữ": "ÖÕ", "Ự": "ÖÏ",
        "ý": "yù", "ỳ": "yø", "ỷ": "yû", "ỹ": "yõ", "ỵ": "î",
        "Ý": "YÙ", "Ỳ": "YØ", "Ỷ": "YÛ", "Ỹ": "YÕ", "Ỵ": "Î",
        "đ": "ñ", "Đ": "Ñ"
    ]

    // Standard TCVN3 (ABC)
    private static let tcvn3Map: [Character: String] = [
        "á": "¸", "à": "µ", "ả": "¶", "ã": "·", "ạ": "¹",
        "Á": "¸", "À": "µ", "Ả": "¶", "Ã": "·", "Ạ": "¹",
        "â": "©", "ấ": "Ê", "ầ": "Ç", "ẩ": "È", "ẫ": "É", "ậ": "Ë",
        "Â": "©", "Ấ": "Ê", "Ầ": "Ç", "Ẩ": "È", "Ẫ": "É", "Ậ": "Ë",
        "ă": "¨", "ắ": "¾", "ằ": "»", "ẳ": "¼", "ẵ": "½", "ặ": "Æ",
        "Ă": "¡", "Ắ": "¾", "Ằ": "»", "Ẳ": "¼", "Ẵ": "½", "Ặ": "Æ",
        "é": "Ð", "è": "Ì", "ẻ": "Î", "ẽ": "Ï", "ẹ": "Ñ",
        "É": "Ð", "È": "Ì", "Ẻ": "Î", "Ẽ": "Ï", "Ẹ": "Ñ",
        "ê": "ª", "ế": "Õ", "ề": "Ò", "ể": "Ó", "ễ": "Ô", "ệ": "Ö",
        "Ê": "£", "Ế": "Õ", "Ề": "Ò", "Ể": "Ó", "Ễ": "Ô", "Ệ": "Ö",
        "í": "Ý", "ì": "×", "ỉ": "Ø", "ĩ": "Ü", "ị": "Þ",
        "Í": "Ý", "Ì": "×", "Ỉ": "Ø", "Ĩ": "Ü", "Ị": "Þ",
        "ó": "ã", "ò": "ß", "ỏ": "á", "õ": "â", "ọ": "ä",
        "Ó": "ã", "Ò": "ß", "Ỏ": "á", "Õ": "â", "Ọ": "ä",
        "ô": "«", "ố": "è", "ồ": "å", "ổ": "æ", "ỗ": "ç", "ộ": "é",
        "Ô": "¤", "Ố": "è", "Ồ": "å", "Ổ": "æ", "Ỗ": "ç", "Ộ": "é",
        "ơ": "¬", "ớ": "í", "ờ": "ê", "ở": "ë", "ỡ": "ì", "ợ": "î",
        "Ơ": "¥", "Ớ": "í", "Ờ": "ê", "Ở": "ë", "Ỡ": "ì", "Ợ": "î",
        "ú": "ó", "ù": "ï", "ủ": "ñ", "ũ": "ò", "ụ": "ô",
        "Ú": "ó", "Ù": "ï", "Ủ": "ñ", "Ũ": "ò", "Ụ": "ô",
        "ư": "­", "ứ": "ø", "ừ": "õ", "ử": "ö", "ữ": "÷", "ự": "ù",
        "Ư": "¦", "Ứ": "ø", "Ừ": "õ", "Ử": "ö", "Ữ": "÷", "Ự": "ù",
        "ý": "ý", "ỳ": "ú", "ỷ": "û", "ỹ": "ü", "ỵ": "þ",
        "Ý": "ý", "Ỳ": "ú", "Ỷ": "û", "Ỹ": "ü", "Ỵ": "þ",
        "đ": "®", "Đ": "§"
    ]
}
