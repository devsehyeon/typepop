import Foundation

/// 맥 키보드의 가상 키 코드 (ANSI 배열 기준, Carbon `kVK_*`와 같은 값).
public enum KeyCode {
    public static let returnKey: UInt16 = 36
    public static let keypadEnter: UInt16 = 76
    public static let tab: UInt16 = 48
    public static let space: UInt16 = 49
    public static let delete: UInt16 = 51          // 지우기 (Backspace)
    public static let forwardDelete: UInt16 = 117
    public static let escape: UInt16 = 53
    public static let leftArrow: UInt16 = 123
    public static let rightArrow: UInt16 = 124
    public static let downArrow: UInt16 = 125
    public static let upArrow: UInt16 = 126
    public static let home: UInt16 = 115
    public static let end: UInt16 = 119
    public static let pageUp: UInt16 = 116
    public static let pageDown: UInt16 = 121

    /// 글자를 넣지 않고 커서만 옮기는 키. 한글 조합을 확정한다.
    public static let navigation: Set<UInt16> = [
        leftArrow, rightArrow, downArrow, upArrow, home, end, pageUp, pageDown, escape,
    ]

    /// F1~F20, 볼륨 같은 기능 키. 아무 효과도 내지 않는다.
    public static let function: Set<UInt16> = [
        122, 120, 99, 118, 96, 97, 98, 100, 101, 109, 103, 111, // F1~F12
        105, 107, 113, 106, 64, 79, 80, 90,                     // F13~F20
        114, 72, 73, 74, 10,                                    // Help, 볼륨, 국제 키
    ]
}

/// 두벌식 자판: 키 코드 → 자모.
public enum TwoSetLayout {
    private static let plain: [UInt16: Character] = [
        12: "ㅂ", 13: "ㅈ", 14: "ㄷ", 15: "ㄱ", 17: "ㅅ",   // q w e r t
        16: "ㅛ", 32: "ㅕ", 34: "ㅑ", 31: "ㅐ", 35: "ㅔ",   // y u i o p
        0: "ㅁ", 1: "ㄴ", 2: "ㅇ", 3: "ㄹ", 5: "ㅎ",        // a s d f g
        4: "ㅗ", 38: "ㅓ", 40: "ㅏ", 37: "ㅣ",              // h j k l
        6: "ㅋ", 7: "ㅌ", 8: "ㅊ", 9: "ㅍ",                 // z x c v
        11: "ㅠ", 45: "ㅜ", 46: "ㅡ",                       // b n m
    ]

    private static let shifted: [UInt16: Character] = [
        12: "ㅃ", 13: "ㅉ", 14: "ㄸ", 15: "ㄲ", 17: "ㅆ",   // Q W E R T
        31: "ㅒ", 35: "ㅖ",                                 // O P
    ]

    /// Shift만 눌렀을 때의 자모. 쌍자음·ㅒ·ㅖ가 아닌 키는 Shift가 없는 자모와 같다.
    public static func jamo(forKeyCode keyCode: UInt16, shift: Bool) -> Character? {
        if shift, let s = shifted[keyCode] { return s }
        return plain[keyCode]
    }
}
