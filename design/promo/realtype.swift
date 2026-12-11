// 소개 영상 녹화용 타자기: 지금 앞에 있는 앱에 진짜 키 입력(CGEvent)을 보낸다.
// 한글은 두벌식 키로 바꿔 한글 입력기를 거치게 하므로, 실제로 칠 때처럼 조합되고 TypePop도 실제 사용처럼 반응한다.
// 접근성 권한이 있는 터미널(또는 앱)에서만 동작한다. 녹화하는 동안에는 키보드와 마우스를 만지지 않아야 한다.
//
// 사용: realtype '<대본>'
//   글자            그대로 친다 (한글은 두벌식 키로)
//   ⏎ ⌫ ⇥ ⎋        Enter, 지우기, Tab, Esc
//   {ko} {en}       입력기를 한글(두벌식) / ABC로 바꾼다
//   {kps n}         1초에 칠 키 수 (기본 9, 매 키마다 조금씩 흔든다)
//   {wait s}        s초 쉰다
//   {cmd x} {cmd shift x}  단축키
//   {click x,y}     화면 좌표(왼쪽 위 원점, pt)를 누른다
import AppKit
import Carbon

let script = CommandLine.arguments.dropFirst().joined(separator: " ")
let source = CGEventSource(stateID: .hidSystemState)

// MARK: 키 코드 (US 배열)

let keyCodes: [Character: CGKeyCode] = [
    "a": 0, "s": 1, "d": 2, "f": 3, "h": 4, "g": 5, "z": 6, "x": 7, "c": 8, "v": 9, "b": 11, "q": 12, "w": 13, "e": 14,
    "r": 15, "y": 16, "t": 17, "1": 18, "2": 19, "3": 20, "4": 21, "6": 22, "5": 23, "=": 24, "9": 25, "7": 26, "-": 27,
    "8": 28, "0": 29, "]": 30, "o": 31, "u": 32, "[": 33, "i": 34, "p": 35, "l": 37, "j": 38, "'": 39, "k": 40, ";": 41,
    "\\": 42, ",": 43, "/": 44, "n": 45, "m": 46, ".": 47, " ": 49, "`": 50,
]
let shifted: [Character: Character] = [
    "!": "1", "@": "2", "#": "3", "$": "4", "%": "5", "^": "6", "&": "7", "*": "8", "(": "9", ")": "0", "_": "-", "+": "=",
    "?": "/", ":": ";", "\"": "'", "<": ",", ">": ".", "{": "[", "}": "]", "|": "\\", "~": "`",
]
let returnKey: CGKeyCode = 36, deleteKey: CGKeyCode = 51, tabKey: CGKeyCode = 48, escapeKey: CGKeyCode = 53

// MARK: 한글 → 두벌식

let initials = ["r", "R", "s", "e", "E", "f", "a", "q", "Q", "t", "T", "d", "w", "W", "c", "z", "x", "v", "g"]
let medials = ["k", "o", "i", "O", "j", "p", "u", "P", "h", "hk", "ho", "hl", "y", "n", "nj", "np", "nl", "b", "m", "ml", "l"]
let finals = ["", "r", "R", "rt", "s", "sw", "sg", "e", "f", "fr", "fa", "fq", "ft", "fx", "fv", "fg", "a", "q", "qt", "t", "T", "d", "w", "c", "z", "x", "v", "g"]
// 낱자 (ㄱ~ㅣ, U+3131~U+3163)
let jamo: [String] = ["r", "R", "rt", "s", "sw", "sg", "e", "E", "f", "fr", "fa", "fq", "ft", "fx", "fv", "fg", "a", "q", "Q", "qt",
                      "t", "T", "d", "w", "W", "c", "z", "x", "v", "g",
                      "k", "o", "i", "O", "j", "p", "u", "P", "h", "hk", "ho", "hl", "y", "n", "nj", "np", "nl", "b", "m", "ml", "l"]

func dubeolsik(_ ch: Character) -> String? {
    guard let scalar = ch.unicodeScalars.first else { return nil }
    let v = Int(scalar.value)
    if (0xAC00...0xD7A3).contains(v) {
        let code = v - 0xAC00
        return initials[code / 588] + medials[(code % 588) / 28] + finals[code % 28]
    }
    if (0x3131...0x3163).contains(v) { return jamo[v - 0x3131] }
    return nil
}

// MARK: 보내기

func post(_ key: CGKeyCode, flags: CGEventFlags = []) {
    for down in [true, false] {
        let e = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down)!
        e.flags = flags
        e.post(tap: .cghidEventTap)
        usleep(down ? 28_000 : 4_000)
    }
}

/// 영문 키 하나 (대문자·기호는 Shift와 함께)
func press(_ c: Character) {
    if let k = keyCodes[c] { post(k) }
    else if c.isUppercase, let k = keyCodes[Character(c.lowercased())] { post(k, flags: .maskShift) }
    else if let base = shifted[c], let k = keyCodes[base] { post(k, flags: .maskShift) }
    else { FileHandle.standardError.write("칠 수 없는 글자: \(c)\n".data(using: .utf8)!) }
}

var kps = 9.0
var rng = SystemRandomNumberGenerator()
func gap(after c: Character? = nil) {
    var gap = 1 / kps * Double.random(in: 0.7...1.3, using: &rng)
    if c == " " { gap *= 1.6 }
    usleep(useconds_t(max(0, gap - 0.032) * 1_000_000))
}

func selectInput(_ id: String) {
    let list = TISCreateInputSourceList([kTISPropertyInputSourceID as String: id] as CFDictionary, false).takeRetainedValue() as! [TISInputSource]
    if let s = list.first { TISSelectInputSource(s) }
    usleep(150_000)
}

func click(_ p: CGPoint) {
    for type in [CGEventType.leftMouseDown, .leftMouseUp] {
        CGEvent(mouseEventSource: source, mouseType: type, mouseCursorPosition: p, mouseButton: .left)!.post(tap: .cghidEventTap)
        usleep(60_000)
    }
}

func command(_ body: String) {
    let parts = body.split(separator: " ").map(String.init)
    guard let name = parts.first else { return }
    switch name {
    case "ko": selectInput("com.apple.inputmethod.Korean.2SetKorean")
    case "en": selectInput("com.apple.keylayout.ABC")
    case "kps": kps = Double(parts[1]) ?? kps
    case "wait": usleep(useconds_t((Double(parts[1]) ?? 0) * 1_000_000))
    case "click":
        let n = parts[1].split(separator: ",").compactMap { Double($0) }
        click(CGPoint(x: n[0], y: n[1]))
    case "cmd":
        var flags: CGEventFlags = .maskCommand
        if parts.contains("shift") { flags.insert(.maskShift) }
        if let last = parts.last?.first, let k = keyCodes[last] { post(k, flags: flags) }
        usleep(200_000)
    default: FileHandle.standardError.write("모르는 명령: {\(body)}\n".data(using: .utf8)!)
    }
}

// MARK: 대본 읽기

var i = script.startIndex
while i < script.endIndex {
    let c = script[i]
    if c == "{", let close = script[i...].firstIndex(of: "}") {
        command(String(script[script.index(after: i)..<close]))
        i = script.index(after: close)
        continue
    }
    switch c {
    case "⏎": post(returnKey); gap()
    case "⌫": post(deleteKey); gap()
    case "⇥": post(tabKey); gap()
    case "⎋": post(escapeKey); gap()
    default:
        if let keys = dubeolsik(c) {
            for k in keys { press(k); gap() }
        } else {
            press(c); gap(after: c)
        }
    }
    i = script.index(after: i)
}
