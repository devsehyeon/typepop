import Foundation

/// 앱이 지금 보여 주는 언어. 시스템 언어를 따르고, 한국어도 영어도 아니면 영어로 보인다 (개발 언어가 영어).
/// 문구는 Localizable.xcstrings에 영어 키와 한국어 번역으로 있다.
enum AppLanguage {
    /// 실제로 고른 번역 (Locale.current는 지역 설정을 따라서 앱 언어와 다를 수 있다)
    static let code = Bundle.main.preferredLocalizations.first ?? "en"

    static var isKorean: Bool { code.hasPrefix("ko") }

    /// 날짜처럼 앱 언어에 맞춰 써야 하는 것에 쓴다.
    static var locale: Locale { Locale(identifier: code) }

    /// 설정을 바꿀 때 미리 터뜨려 보는 글자, 스타일 고르기 그림의 글자
    static var sampleLetter: String { String(localized: "sample.letter", defaultValue: "A") }

    /// Enter를 칠 때 터지는 낱말. 빠르게 쳐서 달아올랐을 때와 아닐 때.
    static let bigWords = words(String(localized: "effect.words.big", defaultValue: "KABOOM!|BOOM!"))
    static let smallWords = words(String(localized: "effect.words.small", defaultValue: "POP!|BAM!|POW!"))

    private static func words(_ list: String) -> [String] {
        list.split(separator: "|").map(String.init)
    }
}
