import Foundation

public enum Tone: Int, CaseIterable, Sendable {
    case none = 0
    case acute = 1  // sắc
    case grave = 2  // huyền
    case hook = 3   // hỏi
    case tilde = 4  // ngã
    case dot = 5    // nặng
}

public enum VowelModifier: Sendable, Equatable {
    case none
    case circumflex // ^ (â, ê, ô)
    case breve      // ˘ (ă)
    case horn       // ơ, ư
}

enum VietnameseTables {
    struct VowelKey: Hashable {
        let base: Character // lowercase: a, e, i, o, u, y
        let modifier: VowelModifier
        let tone: Tone
    }

    private static let map: [VowelKey: Character] = {
        var dict: [VowelKey: Character] = [:]
        func add(_ base: Character, _ modifier: VowelModifier, _ chars: [Character]) {
            for (idx, tone) in Tone.allCases.enumerated() {
                dict[VowelKey(base: base, modifier: modifier, tone: tone)] = chars[idx]
            }
        }

        // a
        add("a", .none, ["a", "á", "à", "ả", "ã", "ạ"])
        add("a", .circumflex, ["â", "ấ", "ầ", "ẩ", "ẫ", "ậ"])
        add("a", .breve, ["ă", "ắ", "ằ", "ẳ", "ẵ", "ặ"])

        // e
        add("e", .none, ["e", "é", "è", "ẻ", "ẽ", "ẹ"])
        add("e", .circumflex, ["ê", "ế", "ề", "ể", "ễ", "ệ"])

        // i
        add("i", .none, ["i", "í", "ì", "ỉ", "ĩ", "ị"])

        // o
        add("o", .none, ["o", "ó", "ò", "ỏ", "õ", "ọ"])
        add("o", .circumflex, ["ô", "ố", "ồ", "ổ", "ỗ", "ộ"])
        add("o", .horn, ["ơ", "ớ", "ờ", "ở", "ỡ", "ợ"])

        // u
        add("u", .none, ["u", "ú", "ù", "ủ", "ũ", "ụ"])
        add("u", .horn, ["ư", "ứ", "ừ", "ử", "ữ", "ự"])

        // y
        add("y", .none, ["y", "ý", "ỳ", "ỷ", "ỹ", "ỵ"])

        return dict
    }()

    static func character(
        base: Character,
        modifier: VowelModifier,
        tone: Tone,
        isUppercase: Bool,
        isDStroke: Bool
    ) -> Character {
        if base == "d" && isDStroke {
            return isUppercase ? "Đ" : "đ"
        }
        let key = VowelKey(base: base, modifier: modifier, tone: tone)
        if let mapped = map[key] {
            if isUppercase {
                return Character(String(mapped).uppercased())
            }
            return mapped
        }
        return isUppercase ? Character(String(base).uppercased()) : base
    }

    static func isVowel(_ base: Character) -> Bool {
        switch base {
        case "a", "e", "i", "o", "u", "y":
            return true
        default:
            return false
        }
    }
}
