import AppKit
import QuartzCore

/// 키 하나. 이벤트 탭(또는 데모)이 만들어서 바로 넘기고, 처리가 끝나면 버린다. 어디에도 저장하지 않는다.
struct KeyInput {
    var keyCode: UInt16
    var shift = false
    var option = false
    var command = false
    var control = false
    var isRepeat = false
    /// 영어 자판 기준으로 이 키가 내는 글자. 한글 입력 중이면 r, k 같은 영문이다.
    var characters = ""
    var isMouseDown = false
}

/// 키를 누른 순간의 커서 정보.
struct CaretInfo {
    /// 코코아 전역 좌표의 커서 사각형. 못 찾으면 nil.
    var rect: CGRect?
    /// 비밀번호 칸이면 true. 아무것도 띄우지 않는다.
    var secure = false
    /// 지금 쓰는 창의 사각형 (커서를 못 찾을 때 어느 화면에 띄울지 고른다).
    var windowFrame: CGRect?
}

/// 키를 받아 한글을 조합하고, 콤보를 세고, 알맞은 효과를 띄운다.
@MainActor
final class TypingCoordinator {
    let engine: PopEngine
    /// 지금 입력 소스가 두벌식인지.
    var isKoreanTwoSet: () -> Bool = { false }
    /// 글자가 터지는 자리. 고정 위치면 커서를 찾았더라도 그 자리에 한 줄로 늘어놓는다.
    var position: PopPosition = .caret {
        didSet {
            guard position != oldValue else { return }
            dropComposition()
            applySpot()
        }
    }
    /// '직접' 자리: 글자 한가운데가 놓일 곳을 화면(Dock 제외)에서 차지하는 비율로.
    var customSpot = CGPoint(x: 0.5, y: 0.3) {
        didSet { if position == .custom { applySpot() } }
    }
    /// 고정 위치를 주 화면에만 띄울지
    var fixedOnMainScreen: Bool {
        get { fallback.mainScreenOnly }
        set { fallback.mainScreenOnly = newValue }
    }

    private func applySpot() {
        switch position {
        case .caret, .bottomCenter: fallback.spot = .bottomCenter
        case .bottomRight: fallback.spot = .bottomRight
        case .custom: fallback.spot = .custom(customSpot)
        }
        fallback.stationary = position != .caret
    }
    private var isFixed: Bool { position != .caret }

    private var composer = HangulComposer()
    private var rhythm = TypingRhythm()
    private var composing: ComposingGlyph?
    private var fallback = FallbackLine()
    private var idleClear: DispatchWorkItem?
    /// 지우기 효과에 쓰려고 마지막에 터뜨린 글자 몇 개를 들고 있는다.
    /// 메모리에만 있고, 3초 쉬거나 커서를 옮기거나 앱을 바꾸면 바로 비운다.
    private var recent: [String] = []
    /// 고정 위치에서 영문·숫자처럼 한 번에 끝나는 글자. 다음 키가 오거나 잠깐 쉬면 터진다.
    /// 그래서 한 자리에서 글자만 바뀌는 것처럼 보인다.
    private var held: (glyph: ComposingGlyph, text: String)?
    private var heldRelease: DispatchWorkItem?

    init(engine: PopEngine) {
        self.engine = engine
    }

    func handle(_ input: KeyInput, caret: CaretInfo) {
        if caret.secure {
            dropComposition()
            return
        }
        let now = CACurrentMediaTime()
        armIdleClear()
        if held != nil, input.isMouseDown || input.keyCode != KeyCode.delete {
            releaseHeld(heat: rhythm.heat(at: now))
        }

        if input.isMouseDown {
            // 클릭하면 입력기도 조합을 확정한다.
            flushComposition(heat: rhythm.heat(at: now))
            fallback.reset()
            recent.removeAll()
            return
        }
        if input.command || input.control {
            flushComposition(heat: rhythm.heat(at: now))
            return
        }
        if KeyCode.function.contains(input.keyCode) { return }
        if KeyCode.navigation.contains(input.keyCode) {
            flushComposition(heat: rhythm.heat(at: now))
            recent.removeAll()
            return
        }

        func anchor() -> CaretAnchor {
            if position == .caret, let rect = caret.rect { return CaretAnchor(rect: rect, isFallback: false) }
            let spot = fallback.anchor(near: caret.windowFrame, now: now)
            guard position == .custom else { return spot }
            // '직접' 자리는 글자 한가운데 기준이라, 글자가 떠오르는 높이만큼 기준선을 내린다.
            return CaretAnchor(rect: spot.rect.offsetBy(dx: 0, dy: -engine.glyphLift), isFallback: true)
        }

        switch input.keyCode {
        case KeyCode.returnKey, KeyCode.keypadEnter:
            flushComposition(heat: rhythm.heat(at: now))
            let hit = rhythm.hit(at: now)
            engine.enter(anchor: anchor(), heat: hit.heat)
            remember("\n")
            fallback.newLine()
            celebrate(hit, anchor())

        case KeyCode.delete:
            let hit = rhythm.hit(at: now)
            if let current = held {
                // 방금 친 글자를 지웠다: 그 자리에서 빨려 들어간다.
                heldRelease?.cancel()
                held = nil
                current.glyph.cancel()
                _ = recent.popLast()
            } else if let event = composer.backspace() {
                switch event {
                case .composing(let text): composing?.update(text, heat: hit.heat)
                case .emptied:
                    composing?.cancel()
                    composing = nil
                case .committed: break
                }
            } else {
                fallback.retreat()
                engine.backspace(anchor: anchor(), heat: hit.heat, removed: recent.popLast())
            }

        case KeyCode.forwardDelete:
            engine.backspace(anchor: anchor(), heat: rhythm.heat(at: now))

        case KeyCode.space, KeyCode.tab:
            flushComposition(heat: rhythm.heat(at: now))
            let hit = rhythm.hit(at: now)
            engine.space(anchor: anchor(), heat: hit.heat)
            remember(" ")
            fallback.advance(by: 16)
            celebrate(hit, anchor())

        default:
            if isKoreanTwoSet(), !input.option,
               let jamo = TwoSetLayout.jamo(forKeyCode: input.keyCode, shift: input.shift) {
                let hit = rhythm.hit(at: now)
                for event in composer.input(jamo) {
                    switch event {
                    case .committed(let text):
                        composing?.commit(text, heat: hit.heat)
                        composing = nil
                        remember(text)
                        fallback.advance()
                    case .composing(let text):
                        if let composing {
                            composing.update(text, heat: hit.heat)
                        } else {
                            composing = engine.beginComposing(text, anchor: anchor(), heat: hit.heat, inPlace: isFixed)
                        }
                    case .emptied: break
                    }
                }
                celebrate(hit, anchor())
            } else if let text = printable(input.characters) {
                flushComposition(heat: rhythm.heat(at: now))
                let hit = rhythm.hit(at: now)
                if isFixed, let glyph = engine.beginComposing(text, anchor: anchor(), heat: hit.heat, inPlace: true) {
                    held = (glyph, text)
                    armHeldRelease()
                } else {
                    engine.popLetter(text, anchor: anchor(), heat: hit.heat)
                }
                remember(text)
                fallback.advance()
                celebrate(hit, anchor())
            }
        }
    }

    /// 앱 전환, 입력 소스 변경, 비밀번호 칸: 터뜨리지 않고 조합을 버린다.
    func dropComposition() {
        composer.reset()
        composing?.dismiss()
        composing = nil
        heldRelease?.cancel()
        held?.glyph.dismiss()
        held = nil
        recent.removeAll()
    }

    func reset() {
        dropComposition()
        rhythm.breakCombo()
        fallback.reset()
    }

    // MARK: 내부

    private func flushComposition(heat: Double) {
        if case .committed(let text)? = composer.flush() {
            composing?.commit(text, heat: heat)
            remember(text)
            fallback.advance()
        }
        composing = nil
    }

    /// 들고 있던 글자를 터뜨린다.
    private func releaseHeld(heat: Double) {
        heldRelease?.cancel()
        heldRelease = nil
        guard let current = held else { return }
        held = nil
        current.glyph.commit(current.text, heat: heat)
    }

    /// 다음 키가 안 오면 커서 옆 글자와 비슷한 때에 저절로 터진다.
    private func armHeldRelease() {
        heldRelease?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            self.releaseHeld(heat: self.rhythm.heat(at: CACurrentMediaTime()))
        }
        heldRelease = work
        DispatchQueue.main.asyncAfter(deadline: .now() + engine.timing.hold + 0.1, execute: work)
    }

    private func remember(_ text: String) {
        recent.append(text)
        if recent.count > 8 { recent.removeFirst() }
    }

    private func celebrate(_ hit: TypingRhythm.Hit, _ anchor: CaretAnchor) {
        if let milestone = hit.milestone {
            engine.milestone(milestone, anchor: anchor, heat: hit.heat)
        }
    }

    private func printable(_ characters: String) -> String? {
        guard let scalar = characters.unicodeScalars.first else { return nil }
        if scalar.value < 0x20 || scalar.value == 0x7F { return nil }
        // F1, 방향키 같은 기능 키는 0xF700대 사설 영역 글자로 들어온다.
        if (0xE000...0xF8FF).contains(scalar.value) { return nil }
        return String(characters.prefix(1))
    }

    /// 잠깐 쉬면 글자 그림 캐시를 비운다. 친 글자를 메모리에도 오래 두지 않는다.
    private func armIdleClear() {
        idleClear?.cancel()
        let work = DispatchWorkItem { [weak self] in
            self?.engine.style.clearCaches()
            self?.recent.removeAll()
        }
        idleClear = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: work)
    }
}

/// 화면 한쪽에 글자를 한 줄로 늘어놓는 자리.
/// 커서 위치를 모를 때, 또는 메뉴에서 고정 위치를 골랐을 때 쓴다.
struct FallbackLine {
    enum Spot: Equatable {
        case bottomCenter, bottomRight
        /// 화면(Dock 제외)에서 차지하는 비율 (0...1, 왼쪽 아래가 0)
        case custom(CGPoint)
    }

    var spot: Spot = .bottomCenter {
        didSet { if spot != oldValue { x = nil } }
    }
    /// true면 옆으로 늘어놓지 않고 늘 같은 한 점에 띄운다 (메뉴에서 고정 위치를 골랐을 때).
    var stationary = false
    /// true면 고정 위치를 늘 주 화면(메뉴 막대가 있는 화면)에 띄운다. false면 치고 있는 앱 창이 있는 화면.
    var mainScreenOnly = false
    private var x: CGFloat?
    private var lastUse: CFTimeInterval = 0
    private var screen: CGRect = .zero
    private let step: CGFloat = 34
    /// 아래 가운데: 가운데에서 좌우로 이만큼 안에서 늘어놓는다.
    private let halfWidth: CGFloat = 260
    /// 오른쪽 아래: 화면 오른쪽 끝에서 띄우는 거리와 줄 길이.
    private let rightMargin: CGFloat = 64
    private let rightWidth: CGFloat = 340
    /// 화면(Dock 제외) 아래쪽에서 띄우는 높이.
    private let bottomMargin: CGFloat = 64

    /// 줄의 왼쪽 끝, 오른쪽 끝, 처음 시작하는 자리.
    private var band: (min: CGFloat, max: CGFloat, start: CGFloat) {
        switch spot {
        case .bottomCenter, .custom:
            return (screen.midX - halfWidth, screen.midX + halfWidth, screen.midX - step * 2)
        case .bottomRight:
            let right = screen.maxX - rightMargin
            return (right - rightWidth, right, right - step * 5)
        }
    }

    /// 고정 위치의 한 점. 오른쪽 아래는 터지는 조각이 화면 밖으로 덜 잘리게 조금 안쪽에 둔다.
    static func fixedPoint(_ spot: Spot, in screen: CGRect) -> CGPoint {
        switch spot {
        case .bottomCenter: return CGPoint(x: screen.midX, y: screen.minY + 64)
        case .bottomRight: return CGPoint(x: screen.maxX - 64 - 90, y: screen.minY + 64)
        case .custom(let f): return CGPoint(x: screen.minX + f.x * screen.width, y: screen.minY + f.y * screen.height)
        }
    }

    mutating func anchor(near window: CGRect?, now: CFTimeInterval) -> CaretAnchor {
        let target = mainScreenOnly && stationary ? Self.mainScreen : Self.screen(for: window)
        if stationary {
            screen = target
            let point = Self.fixedPoint(spot, in: target)
            return CaretAnchor(rect: CGRect(x: point.x, y: point.y, width: 0, height: 24), isFallback: true)
        }
        if target != screen || now - lastUse > 1.6 || x == nil {
            screen = target
            x = band.start
        }
        lastUse = now
        let rect = CGRect(x: x ?? band.start, y: target.minY + bottomMargin, width: 0, height: 24)
        return CaretAnchor(rect: rect, isFallback: true)
    }

    mutating func advance(by amount: CGFloat? = nil) {
        guard !stationary, var current = x else { return }
        current += amount ?? step
        if current > band.max { current = band.min }
        x = current
    }

    mutating func retreat() {
        guard !stationary, let current = x else { return }
        x = max(band.min, current - step)
    }

    mutating func newLine() { x = nil }
    mutating func reset() { x = nil }

    /// 메뉴 막대가 있는 화면
    static var mainScreen: CGRect {
        (NSScreen.screens.first ?? NSScreen.main)?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
    }

    private static func screen(for window: CGRect?) -> CGRect {
        let screens = NSScreen.screens
        if let window {
            let best = screens.max { a, b in
                a.frame.intersection(window).area < b.frame.intersection(window).area
            }
            if let best, best.frame.intersects(window) { return best.visibleFrame }
        }
        return (NSScreen.main ?? screens.first)?.visibleFrame ?? CGRect(x: 0, y: 0, width: 1440, height: 900)
    }
}

private extension CGRect {
    var area: CGFloat { isNull ? 0 : width * height }
}
