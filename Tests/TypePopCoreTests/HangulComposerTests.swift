import XCTest
@testable import TypePopCore

final class HangulComposerTests: XCTestCase {

    /// 자모를 차례로 넣고, 확정된 글자와 마지막 조합 상태를 돌려준다.
    private func type(_ jamos: String, flush: Bool = false) -> (committed: String, composing: String?, trail: [String]) {
        var composer = HangulComposer()
        var committed = ""
        var trail: [String] = []
        for j in jamos {
            for event in composer.input(j) {
                switch event {
                case .committed(let s): committed += s
                case .composing(let s): trail.append(s)
                case .emptied: break
                }
            }
        }
        if flush, case .committed(let s)? = composer.flush() { committed += s }
        return (committed, composer.current, trail)
    }

    func testComposesHanStepByStep() {
        let result = type("ㅎㅏㄴ")
        XCTAssertEqual(result.trail, ["ㅎ", "하", "한"])
        XCTAssertEqual(result.committed, "")
        XCTAssertEqual(result.composing, "한")
    }

    func testFinalMovesToNextSyllable() {
        // 한 + ㅏ → 하 + 나
        let result = type("ㅎㅏㄴㅏ")
        XCTAssertEqual(result.committed, "하")
        XCTAssertEqual(result.composing, "나")
    }

    func testSentence() {
        XCTAssertEqual(type("ㅎㅏㄴㄱㅡㄹ", flush: true).committed, "한글")
        XCTAssertEqual(type("ㅇㅏㄴㄴㅕㅇㅎㅏㅅㅔㅇㅛ", flush: true).committed, "안녕하세요")
        XCTAssertEqual(type("ㅌㅏㅈㅏㅍㅏㅇㅍㅏㅇ", flush: true).committed, "타자팡팡")
    }

    func testCompoundVowels() {
        XCTAssertEqual(type("ㅇㅗㅐ", flush: true).committed, "왜")
        XCTAssertEqual(type("ㄱㅜㅓㄴ", flush: true).committed, "권")
        XCTAssertEqual(type("ㅇㅡㅣㅅㅏ", flush: true).committed, "의사")
    }

    func testCompoundFinalsSplitOnVowel() {
        XCTAssertEqual(type("ㄷㅏㄹㄱ", flush: true).committed, "닭")
        // 닭 + ㅏ → 달 + 가
        XCTAssertEqual(type("ㄷㅏㄹㄱㅏ", flush: true).committed, "달가")
        XCTAssertEqual(type("ㅇㅓㅂㅅㅇㅓ", flush: true).committed, "없어")
    }

    func testDoubleConsonants() {
        XCTAssertEqual(type("ㄲㅗㅊ", flush: true).committed, "꽃")
        // ㄸ은 받침이 될 수 없어서 새 글자가 된다.
        XCTAssertEqual(type("ㅇㅏㄸㅏ", flush: true).committed, "아따")
        XCTAssertEqual(type("ㅇㅣㅆㅇㅓ", flush: true).committed, "있어")
    }

    func testLoneJamo() {
        XCTAssertEqual(type("ㅋㅋㅋ", flush: true).committed, "ㅋㅋㅋ")
        XCTAssertEqual(type("ㅠㅠ", flush: true).committed, "ㅠㅠ")
        XCTAssertEqual(type("ㅏㄴ", flush: true).committed, "ㅏㄴ")
    }

    func testBackspaceRemovesLastJamo() {
        var composer = HangulComposer()
        _ = "ㄷㅏㄹㄱ".map { composer.input($0) }
        XCTAssertEqual(composer.current, "닭")
        XCTAssertEqual(composer.backspace(), .composing("달"))
        XCTAssertEqual(composer.backspace(), .composing("다"))
        XCTAssertEqual(composer.backspace(), .composing("ㄷ"))
        XCTAssertEqual(composer.backspace(), .emptied)
        XCTAssertNil(composer.backspace())
    }

    func testBackspaceSplitsCompoundVowel() {
        var composer = HangulComposer()
        _ = "ㅇㅗㅐ".map { composer.input($0) }
        XCTAssertEqual(composer.backspace(), .composing("오"))
    }

    func testBackspaceAfterCarry() {
        // 한 + ㅏ → 하 + 나, 지우면 ㄴ이 남는다 (맥 입력기와 같다).
        var composer = HangulComposer()
        _ = "ㅎㅏㄴㅏ".map { composer.input($0) }
        XCTAssertEqual(composer.backspace(), .composing("ㄴ"))
    }

    func testEventsOrder() {
        var composer = HangulComposer()
        _ = "ㅎㅏㄴ".map { composer.input($0) }
        XCTAssertEqual(composer.input("ㅏ"), [.committed("하"), .composing("나")])
        XCTAssertEqual(composer.input("ㄱ"), [.composing("낙")])
        XCTAssertEqual(composer.input("ㄱ"), [.committed("낙"), .composing("ㄱ")])
    }

    func testLayout() {
        XCTAssertEqual(TwoSetLayout.jamo(forKeyCode: 15, shift: false), "ㄱ")
        XCTAssertEqual(TwoSetLayout.jamo(forKeyCode: 15, shift: true), "ㄲ")
        XCTAssertEqual(TwoSetLayout.jamo(forKeyCode: 40, shift: true), "ㅏ")
        XCTAssertEqual(TwoSetLayout.jamo(forKeyCode: 31, shift: true), "ㅒ")
        XCTAssertNil(TwoSetLayout.jamo(forKeyCode: KeyCode.space, shift: false))
    }
}

final class TypingRhythmTests: XCTestCase {
    func testComboContinuesAndBreaks() {
        var rhythm = TypingRhythm()
        XCTAssertEqual(rhythm.hit(at: 0).combo, 1)
        XCTAssertEqual(rhythm.hit(at: 0.2).combo, 2)
        XCTAssertEqual(rhythm.hit(at: 0.4).combo, 3)
        XCTAssertEqual(rhythm.hit(at: 2.0).combo, 1)
    }

    func testHeatRisesWithSpeed() {
        var rhythm = TypingRhythm()
        var slow = 0.0
        for i in 0..<10 { slow = rhythm.hit(at: Double(i) * 0.5).heat }
        var fast = TypingRhythm()
        var hot = 0.0
        for i in 0..<30 { hot = fast.hit(at: Double(i) * 0.08).heat }
        XCTAssertLessThan(slow, 0.05)
        XCTAssertGreaterThan(hot, 0.95)
        XCTAssertEqual(fast.heat(at: 30 * 0.08 + 5), 0)
    }

    func testMilestones() {
        var rhythm = TypingRhythm()
        var hits: [Int] = []
        for i in 0..<320 {
            if let m = rhythm.hit(at: Double(i) * 0.1).milestone { hits.append(m) }
        }
        XCTAssertEqual(hits, [30, 60, 100, 200, 300])
    }
}

final class KeyScriptTests: XCTestCase {
    /// 대본을 키로 풀고, 그 키를 다시 조합기에 넣으면 원래 글자가 나와야 한다.
    func testHangulRoundTrip() {
        for word in ["안녕하세요", "닭갈비", "왜요", "꽃잎", "없어요", "의자", "뷁"] {
            var composer = HangulComposer()
            var out = ""
            for step in KeyScript.parse("{ko}" + word) {
                guard case let .key(code, shift, _) = step, let j = TwoSetLayout.jamo(forKeyCode: code, shift: shift) else { continue }
                for e in composer.input(j) { if case .committed(let s) = e { out += s } }
            }
            if case .committed(let s)? = composer.flush() { out += s }
            XCTAssertEqual(out, word)
        }
    }

    func testEnglishAndControls() {
        let steps = KeyScript.parse("{en}Hi!⏎{wait 0.3}⌫")
        XCTAssertEqual(steps[1], .key(code: 4, shift: true, characters: "H"))
        XCTAssertEqual(steps[3], .key(code: 18, shift: true, characters: "!"))
        XCTAssertEqual(steps[4], .key(code: KeyCode.returnKey, shift: false, characters: "\r"))
        XCTAssertEqual(steps[5], .wait(0.3))
    }

    func testStyleAndPositionCommands() {
        let steps = KeyScript.parse("{style pixel}{pos bottomRight}{pos}{set fx 0}{set size}")
        XCTAssertEqual(steps, [.style("pixel"), .position("bottomRight"), .position("caret"), .setting("fx", "0")])
    }
}

final class TypingLogTests: XCTestCase {
    private var calendar: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Seoul")!
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        calendar.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    func testCountsPerDayAndZeroFilledWeek() {
        var log = TypingLog()
        log.add(at: date(2026, 12, 9, 0), calendar: calendar)
        log.add(5, at: date(2026, 12, 9, 23), calendar: calendar)
        log.add(2, at: date(2026, 12, 7), calendar: calendar)
        XCTAssertEqual(log.count(on: date(2026, 12, 9), calendar: calendar), 6)
        XCTAssertEqual(TypingLog.dayKey(date(2026, 12, 9), calendar: calendar), "2026-12-09")
        let week = log.lastDays(7, endingAt: date(2026, 12, 9), calendar: calendar)
        XCTAssertEqual(week.map(\.count), [0, 0, 0, 0, 2, 0, 6])
        XCTAssertEqual(log.best?.day, "2026-12-09")
    }

    func testPruneKeepsRecentDays() {
        var log = TypingLog(counts: ["2026-09-01": 10, "2026-10-11": 3, "2026-12-09": 1])
        log.keepDays = 60
        log.prune(now: date(2026, 12, 9), calendar: calendar)
        XCTAssertEqual(Set(log.counts.keys), ["2026-10-11", "2026-12-09"])
    }
}

final class CountFormatTests: XCTestCase {
    func testCompactStaysShort() {
        XCTAssertEqual(CountFormat.compact(0), "0")
        XCTAssertEqual(CountFormat.compact(987), "987")
        XCTAssertEqual(CountFormat.compact(9_999), "9,999")
        XCTAssertEqual(CountFormat.compact(10_000), "1만")
        XCTAssertEqual(CountFormat.compact(12_345), "1.2만")
        XCTAssertEqual(CountFormat.compact(99_999), "9.9만")
        XCTAssertEqual(CountFormat.compact(100_000), "10만")
        XCTAssertEqual(CountFormat.compact(1_234_567), "123만")
        XCTAssertEqual(CountFormat.compact(99_999_999), "9,999만")
        XCTAssertEqual(CountFormat.compact(150_000_000), "1.5억")
        // 영어: K, M, B
        XCTAssertEqual(CountFormat.compact(9_999, korean: false), "9,999")
        XCTAssertEqual(CountFormat.compact(10_000, korean: false), "10K")
        XCTAssertEqual(CountFormat.compact(12_345, korean: false), "12.3K")
        XCTAssertEqual(CountFormat.compact(99_999, korean: false), "99.9K")
        XCTAssertEqual(CountFormat.compact(123_456, korean: false), "123K")
        XCTAssertEqual(CountFormat.compact(1_234_567, korean: false), "1.2M")
        XCTAssertEqual(CountFormat.compact(12_345_678, korean: false), "12.3M")
        XCTAssertEqual(CountFormat.compact(123_456_789, korean: false), "123M")
        XCTAssertEqual(CountFormat.compact(1_500_000_000, korean: false), "1.5B")
        XCTAssertEqual(CountFormat.full(123_456), "123,456")
    }
}
