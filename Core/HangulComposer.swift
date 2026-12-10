import Foundation

/// 두벌식 한글 조합기.
///
/// 이벤트 탭은 입력기를 거치기 전의 키 값만 받으므로, 화면에 ㅎ → 하 → 한 처럼
/// 조합되는 모습을 보여 주려면 입력기와 같은 규칙으로 직접 조합해야 한다.
/// 지금 조합 중인 한 글자만 메모리에 들고 있고, 글자가 완성되면 바로 내보내고 잊는다.
public struct HangulComposer: Sendable {

    public enum Event: Equatable, Sendable {
        /// 조합 중인 글자가 바뀌었다 (예: "ㅎ" → "하").
        case composing(String)
        /// 한 글자가 완성됐다. 이 글자는 더 이상 바뀌지 않는다.
        case committed(String)
        /// 지우기로 조합 중이던 글자가 모두 사라졌다.
        case emptied
    }

    /// 지금 조합 중인 글자를 이루는 자모를 친 순서대로 둔다.
    /// 지우기는 마지막에 친 자모 하나를 빼고 다시 계산한다 (왜 → 오, 닭 → 달).
    private var strokes: [Character] = []

    public init() {}

    public var isComposing: Bool { !strokes.isEmpty }

    /// 지금 조합 중인 글자. 없으면 nil.
    public var current: String? {
        guard !strokes.isEmpty else { return nil }
        return Syllable(replaying: strokes).text
    }

    /// 자모 하나를 넣는다.
    public mutating func input(_ jamo: Character) -> [Event] {
        guard Jamo.isConsonant(jamo) || Jamo.isVowel(jamo) else { return [] }
        let syllable = Syllable(replaying: strokes)
        switch syllable.adding(jamo) {
        case .merged:
            strokes.append(jamo)
            return [.composing(Syllable(replaying: strokes).text)]
        case .split(let finished, let carried):
            // 끝소리가 다음 글자 첫소리로 넘어가는 경우 (한 + ㅏ → 하 + 나)
            strokes = carried + [jamo]
            return [.committed(finished), .composing(Syllable(replaying: strokes).text)]
        case .startNew:
            let finished = syllable.text
            strokes = [jamo]
            var events: [Event] = []
            if !finished.isEmpty { events.append(.committed(finished)) }
            events.append(.composing(Syllable(replaying: strokes).text))
            return events
        }
    }

    /// 지우기. 조합 중이면 마지막 자모를 빼고, 아니면 nil (앱의 글자가 지워진다).
    public mutating func backspace() -> Event? {
        guard !strokes.isEmpty else { return nil }
        strokes.removeLast()
        if strokes.isEmpty { return .emptied }
        return .composing(Syllable(replaying: strokes).text)
    }

    /// 조합 중인 글자를 확정한다 (스페이스, 문장 부호, 엔터, 방향키, 클릭 등).
    public mutating func flush() -> Event? {
        guard !strokes.isEmpty else { return nil }
        let text = Syllable(replaying: strokes).text
        strokes.removeAll()
        return .committed(text)
    }

    /// 아무것도 내보내지 않고 조합을 버린다 (앱 전환, 입력 소스 변경, 비밀번호 칸).
    public mutating func reset() {
        strokes.removeAll()
    }
}

// MARK: - 한 글자의 조합 상태

private struct Syllable {
    var initial: Character?
    var medial: Character?
    var final: Character?
    /// 겹받침을 이루는 두 자음 (닭의 ㄹ, ㄱ). 모음이 오면 뒤 자음만 다음 글자로 넘긴다.
    var finalParts: [Character] = []

    enum AddResult {
        case merged
        case split(finished: String, carried: [Character])
        case startNew
    }

    init() {}

    init(replaying strokes: [Character]) {
        self.init()
        for jamo in strokes {
            if case .merged = adding(jamo) {
                apply(jamo)
            } else {
                // strokes는 한 글자 안에서만 쌓이므로 여기에 오지 않는다.
                assertionFailure("한 글자 안에서 조합이 끊겼어요")
            }
        }
    }

    var isEmpty: Bool { initial == nil && medial == nil && final == nil }

    var text: String {
        switch (initial, medial) {
        case let (i?, m?):
            return String(Jamo.compose(initial: i, medial: m, final: final))
        case let (i?, nil):
            return String(i)
        case let (nil, m?):
            return String(m)
        case (nil, nil):
            return ""
        }
    }

    func adding(_ jamo: Character) -> AddResult {
        if Jamo.isConsonant(jamo) {
            switch (initial, medial, final) {
            case (nil, nil, nil):
                return .merged
            case (_?, _?, nil):
                return Jamo.canBeFinal(jamo) ? .merged : .startNew
            case (_?, _?, let f?):
                return Jamo.compoundFinal(f, jamo) != nil ? .merged : .startNew
            default:
                return .startNew
            }
        } else {
            switch (initial, medial, final) {
            case (nil, nil, nil), (_?, nil, nil):
                return .merged
            case (_, let m?, nil):
                return Jamo.compoundVowel(m, jamo) != nil ? .merged : .startNew
            case (let i?, let m?, _?):
                // 끝소리를 다음 글자로 넘긴다.
                if finalParts.count == 2 {
                    let kept = Jamo.compose(initial: i, medial: m, final: finalParts[0])
                    return .split(finished: String(kept), carried: [finalParts[1]])
                }
                let kept = Jamo.compose(initial: i, medial: m, final: nil)
                return .split(finished: String(kept), carried: [final!])
            default:
                return .startNew
            }
        }
    }

    mutating func apply(_ jamo: Character) {
        if Jamo.isConsonant(jamo) {
            if initial == nil, medial == nil {
                initial = jamo
            } else if let f = final, let compound = Jamo.compoundFinal(f, jamo) {
                final = compound
                finalParts = [f, jamo]
            } else {
                final = jamo
                finalParts = [jamo]
            }
        } else {
            if let m = medial, let compound = Jamo.compoundVowel(m, jamo) {
                medial = compound
            } else {
                medial = jamo
            }
        }
    }
}

// MARK: - 자모 표

public enum Jamo {
    static let initials: [Character] = Array("ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ")
    static let medials: [Character] = Array("ㅏㅐㅑㅒㅓㅔㅕㅖㅗㅘㅙㅚㅛㅜㅝㅞㅟㅠㅡㅢㅣ")
    /// 인덱스 0은 받침 없음.
    static let finals: [Character] = Array(" ㄱㄲㄳㄴㄵㄶㄷㄹㄺㄻㄼㄽㄾㄿㅀㅁㅂㅄㅅㅆㅇㅈㅊㅋㅌㅍㅎ")

    static let vowelPairs: [String: Character] = [
        "ㅗㅏ": "ㅘ", "ㅗㅐ": "ㅙ", "ㅗㅣ": "ㅚ",
        "ㅜㅓ": "ㅝ", "ㅜㅔ": "ㅞ", "ㅜㅣ": "ㅟ",
        "ㅡㅣ": "ㅢ",
    ]

    static let finalPairs: [String: Character] = [
        "ㄱㅅ": "ㄳ", "ㄴㅈ": "ㄵ", "ㄴㅎ": "ㄶ",
        "ㄹㄱ": "ㄺ", "ㄹㅁ": "ㄻ", "ㄹㅂ": "ㄼ", "ㄹㅅ": "ㄽ", "ㄹㅌ": "ㄾ", "ㄹㅍ": "ㄿ", "ㄹㅎ": "ㅀ",
        "ㅂㅅ": "ㅄ",
    ]

    public static func isConsonant(_ c: Character) -> Bool { initials.contains(c) }
    public static func isVowel(_ c: Character) -> Bool { medials.contains(c) }
    static func canBeFinal(_ c: Character) -> Bool { finals.dropFirst().contains(c) }

    static func compoundVowel(_ a: Character, _ b: Character) -> Character? {
        vowelPairs[String([a, b])]
    }

    static func compoundFinal(_ a: Character, _ b: Character) -> Character? {
        finalPairs[String([a, b])]
    }

    static func compose(initial: Character, medial: Character, final: Character?) -> Character {
        let i = initials.firstIndex(of: initial)!
        let m = medials.firstIndex(of: medial)!
        let f = final.flatMap { finals.firstIndex(of: $0) } ?? 0
        let scalar = Unicode.Scalar(0xAC00 + (i * 21 + m) * 28 + f)!
        return Character(scalar)
    }
}
