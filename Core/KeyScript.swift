import Foundation

/// 데모와 자동 점검용 타자 대본. 사람이 칠 키를 차례로 적는다.
///
/// - 일반 글자: 그대로 적는다. 한글은 두벌식 자판에서 칠 키로 풀어 낸다 (한 → ㅎ ㅏ ㄴ).
/// - `{ko}` `{en}`: 입력 소스를 두벌식 / 영어로 바꾼다.
/// - `⏎` 엔터, `⌫` 지우기, `{wait 0.6}` 쉬기, `{cps 9}` 초당 타수, `{dark}` `{light}` 데모 창 색,
///   `{style neon}` 효과 스타일 바꾸기, `{pos bottomRight}` 터지는 자리 바꾸기,
///   `{set fx 0}` `{set size 2}` `{set combo off}` 설정 바꾸기.
public enum KeyScript {
    public enum Step: Equatable, Sendable {
        case key(code: UInt16, shift: Bool, characters: String)
        case wait(Double)
        case rate(Double)
        case korean(Bool)
        case appearance(dark: Bool)
        case style(String)
        case position(String)
        case setting(String, String)
    }

    public static func parse(_ script: String) -> [Step] {
        var steps: [Step] = []
        var korean = false
        var i = script.startIndex
        while i < script.endIndex {
            let ch = script[i]
            if ch == "{", let close = script[i...].firstIndex(of: "}") {
                let command = script[script.index(after: i)..<close].split(separator: " ")
                switch command.first {
                case "ko": korean = true; steps.append(.korean(true))
                case "en": korean = false; steps.append(.korean(false))
                case "wait": steps.append(.wait(Double(command.dropFirst().first ?? "0.5") ?? 0.5))
                case "cps": steps.append(.rate(Double(command.dropFirst().first ?? "6") ?? 6))
                case "dark": steps.append(.appearance(dark: true))
                case "light": steps.append(.appearance(dark: false))
                case "style": steps.append(.style(String(command.dropFirst().first ?? "sticker")))
                case "pos": steps.append(.position(String(command.dropFirst().first ?? "caret")))
                case "set" where command.count >= 3: steps.append(.setting(String(command[1]), String(command[2])))
                default: break
                }
                i = script.index(after: close)
                continue
            }
            switch ch {
            case "⏎": steps.append(.key(code: KeyCode.returnKey, shift: false, characters: "\r"))
            case "⌫": steps.append(.key(code: KeyCode.delete, shift: false, characters: "\u{8}"))
            case " ": steps.append(.key(code: KeyCode.space, shift: false, characters: " "))
            default:
                if korean, let jamos = decomposeHangul(ch) {
                    for jamo in jamos {
                        if let key = TwoSetLayout.key(for: jamo) {
                            steps.append(.key(code: key.code, shift: key.shift, characters: key.latin))
                        }
                    }
                } else if let key = USLayout.key(for: ch) {
                    steps.append(.key(code: key.code, shift: key.shift, characters: String(ch)))
                }
            }
            i = script.index(after: i)
        }
        return steps
    }

    /// 한글 글자 하나를 두벌식으로 칠 자모 순서로 푼다. 겹모음·겹받침은 두 키로 나눈다.
    public static func decomposeHangul(_ ch: Character) -> [Character]? {
        guard let scalar = ch.unicodeScalars.first, ch.unicodeScalars.count == 1 else { return nil }
        let v = Int(scalar.value)
        if (0xAC00...0xD7A3).contains(v) {
            let index = v - 0xAC00
            let initial = Jamo.initials[index / (21 * 28)]
            let medial = Jamo.medials[(index % (21 * 28)) / 28]
            let finalIndex = index % 28
            var out: [Character] = [initial]
            out += split(medial, Jamo.vowelPairs)
            if finalIndex > 0 { out += split(Jamo.finals[finalIndex], Jamo.finalPairs) }
            return out
        }
        if Jamo.isConsonant(ch) || Jamo.isVowel(ch) { return [ch] }
        if let pair = Jamo.finalPairs.first(where: { $0.value == ch }) { return Array(pair.key) }
        if let pair = Jamo.vowelPairs.first(where: { $0.value == ch }) { return Array(pair.key) }
        return nil
    }

    private static func split(_ jamo: Character, _ table: [String: Character]) -> [Character] {
        if let pair = table.first(where: { $0.value == jamo }) { return Array(pair.key) }
        return [jamo]
    }
}

extension TwoSetLayout {
    /// 자모를 치는 키. latin은 영어 자판에서 같은 키를 눌렀을 때 나오는 글자.
    public static func key(for target: Character) -> (code: UInt16, shift: Bool, latin: String)? {
        for (code, latin) in USLayout.letters where TwoSetLayout.jamo(forKeyCode: code, shift: false) == target {
            return (code, false, latin)
        }
        for (code, latin) in USLayout.letters where TwoSetLayout.jamo(forKeyCode: code, shift: true) == target {
            return (code, true, latin.uppercased())
        }
        return nil
    }
}

/// 미국 영어 자판: 글자 → 키 코드.
public enum USLayout {
    static let letters: [(UInt16, String)] = [
        (0, "a"), (11, "b"), (8, "c"), (2, "d"), (14, "e"), (3, "f"), (5, "g"), (4, "h"), (34, "i"),
        (38, "j"), (40, "k"), (37, "l"), (46, "m"), (45, "n"), (31, "o"), (35, "p"), (12, "q"), (15, "r"),
        (1, "s"), (17, "t"), (32, "u"), (9, "v"), (13, "w"), (7, "x"), (16, "y"), (6, "z"),
    ]

    private static let plain: [Character: UInt16] = {
        var map: [Character: UInt16] = [:]
        for (code, latin) in letters { map[Character(latin)] = code }
        let others: [(Character, UInt16)] = [
            ("1", 18), ("2", 19), ("3", 20), ("4", 21), ("5", 23), ("6", 22), ("7", 26), ("8", 28), ("9", 25), ("0", 29),
            ("-", 27), ("=", 24), ("[", 33), ("]", 30), ("\\", 42), (";", 41), ("'", 39), (",", 43), (".", 47), ("/", 44), ("`", 50),
        ]
        for (c, code) in others { map[c] = code }
        return map
    }()

    private static let shifted: [Character: Character] = [
        "!": "1", "@": "2", "#": "3", "$": "4", "%": "5", "^": "6", "&": "7", "*": "8", "(": "9", ")": "0",
        "_": "-", "+": "=", "{": "[", "}": "]", "|": "\\", ":": ";", "\"": "'", "<": ",", ">": ".", "?": "/", "~": "`",
    ]

    public static func key(for ch: Character) -> (code: UInt16, shift: Bool)? {
        if let code = plain[ch] { return (code, false) }
        if let base = shifted[ch], let code = plain[base] { return (code, true) }
        if ch.isUppercase, let lower = ch.lowercased().first, let code = plain[lower] { return (code, true) }
        return nil
    }
}
