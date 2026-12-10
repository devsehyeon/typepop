import AppKit
import QuartzCore

/// 시안·시연 영상을 만들 때 쓰는 데모 창. 실제 키보드 대신 대본대로 "타자"를 친다.
///
/// 대본의 키는 진짜 키 입력과 똑같은 길(TypingCoordinator)로 들어가고, 커서 위치는 데모 창의
/// 글 상자에서 가져온다. 권한이 없어도 돌아가고, 다른 앱의 입력을 건드리지 않는다.
@MainActor
final class DemoController {
    static let defaultScript =
        "{light}{ko}{cps 7}안녕하세요 {wait 0.2}타자 칠 때마다 팡팡!{wait 0.25}⏎" +
        "{wait 0.35}{en}{cps 8}Hello, TypePop!{wait 0.3}⌫⌫⌫⌫{wait 0.15}{cps 7}Pop!{wait 0.2}⏎" +
        "{wait 0.5}{dark}{ko}{cps 14}빠르게 치면 점점 달아오르고 콤보가 터져요{wait 0.25}⏎"

    private let model: AppModel
    private let options: LaunchOptions
    private let panel: NSPanel
    private let textView: NSTextView
    private let caret = CALayer()
    private let documentView: NSView
    private var steps: [KeyScript.Step] = []
    private var index = 0
    private var rate: Double = 7
    private var korean = false
    private var mirror = HangulComposer()

    init(model: AppModel, options: LaunchOptions) {
        self.model = model
        self.options = options

        let size = options.demoFrame?.size ?? CGSize(width: 640, height: 640)
        let mainHeight = NSScreen.screens.first?.frame.height ?? 900
        let origin: CGPoint
        if let f = options.demoFrame {
            origin = CGPoint(x: f.minX, y: mainHeight - f.minY - f.height)
        } else {
            let screen = NSScreen.main?.visibleFrame ?? .zero
            origin = CGPoint(x: screen.midX - size.width / 2, y: screen.midY - size.height / 2)
        }
        // 테두리 없는 네모 창: 녹화할 때 둥근 모서리 밖이 찍히지 않는다.
        panel = NSPanel(
            contentRect: CGRect(origin: origin, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered, defer: false
        )
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isMovableByWindowBackground = false
        panel.hasShadow = false
        // 데모 창이 사용자의 클릭·키 입력을 가로채지 않게 한다.
        panel.ignoresMouseEvents = true
        panel.setFrame(CGRect(origin: origin, size: size), display: false)

        documentView = NSView(frame: CGRect(origin: .zero, size: size))
        documentView.wantsLayer = true
        // 글자가 위로 튀어 오를 자리를 남기려고 글은 창의 아래쪽 60%에서 시작한다.
        let inset: CGFloat = 90
        let top = size.height * 0.36
        textView = NSTextView(frame: CGRect(x: inset, y: 40, width: size.width - inset * 2, height: size.height - 40 - top))
        textView.isEditable = true
        textView.isRichText = false
        textView.drawsBackground = false
        textView.textContainerInset = .zero
        textView.textContainer?.lineFragmentPadding = 0
        textView.font = NSFont(name: "AppleSDGothicNeo-Medium", size: 30) ?? .systemFont(ofSize: 30)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 12
        textView.defaultParagraphStyle = paragraph
        textView.typingAttributes[.paragraphStyle] = paragraph
        textView.insertionPointColor = .clear
        documentView.addSubview(textView)
        caret.bounds = CGRect(x: 0, y: 0, width: 3, height: 34)
        caret.cornerRadius = 1.5
        documentView.layer?.addSublayer(caret)
        panel.contentView = documentView
        setAppearance(dark: false)
    }

    func start() {
        steps = KeyScript.parse(options.demoScript ?? Self.defaultScript)
        model.coordinator.isKoreanTwoSet = { [weak self] in self?.korean ?? false }
        panel.orderFrontRegardless()
        model.overlay.keepComposited()
        // 사용자가 메뉴에서 바꾼 설정과 상관없이 기본값으로 시작한다 (대본의 {pos}, {set}으로 바꾼다).
        model.useDefaultsForDemo()
        placeCaret()
        blinkCaret(true)
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) { self.next() }
    }

    private func next() {
        guard index < steps.count else {
            blinkCaret(true)
            if options.demoQuit {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) { NSApp.terminate(nil) }
            }
            return
        }
        let step = steps[index]
        index += 1
        switch step {
        case .wait(let seconds):
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { self.next() }
            return
        case .rate(let cps):
            rate = cps
        case .korean(let on):
            korean = on
        case .appearance(let dark):
            setAppearance(dark: dark)
        case .setting(let name, let value):
            model.useSettingForDemo(name, value)
        case .position(let name):
            if let value = PopPosition(rawValue: name) { model.usePositionForDemo(value) }
        case .style(let name):
            if let id = PopStyleID(rawValue: name) { model.useStyleForDemo(id, keepEffects: true) }
        case .key(let code, let shift, let characters):
            blinkCaret(false)
            type(code: code, shift: shift, characters: characters)
            let jitter = Double.random(in: 0.7...1.35)
            DispatchQueue.main.asyncAfter(deadline: .now() + jitter / rate) { self.next() }
            return
        }
        next()
    }

    // MARK: 타자

    private func type(code: UInt16, shift: Bool, characters: String) {
        // 1) 글 상자에 글자를 넣는다 (입력기처럼 한글은 조합 중 글자를 밑줄로 보여 준다).
        switch code {
        case KeyCode.returnKey:
            commitMirror()
            textView.insertNewline(nil)
        case KeyCode.delete:
            if mirror.isComposing {
                switch mirror.backspace() {
                case .composing(let s)?: setMarked(s)
                default:
                    setMarked("")
                    textView.unmarkText()
                }
            } else {
                textView.deleteBackward(nil)
            }
        case KeyCode.space:
            commitMirror()
            insert(" ")
        default:
            if korean, let jamo = TwoSetLayout.jamo(forKeyCode: code, shift: shift) {
                for event in mirror.input(jamo) {
                    switch event {
                    case .committed(let s): insert(s)
                    case .composing(let s): setMarked(s)
                    case .emptied: break
                    }
                }
            } else {
                commitMirror()
                insert(characters)
            }
        }
        placeCaret()

        // 2) 진짜 키 입력과 같은 길로 효과를 띄운다.
        var input = KeyInput(keyCode: code)
        input.shift = shift
        input.characters = characters
        model.coordinator.handle(input, caret: CaretInfo(rect: caretScreenRect(), secure: false, windowFrame: panel.frame))
    }

    private func insert(_ s: String) {
        textView.insertText(s, replacementRange: NSRange(location: NSNotFound, length: 0))
    }

    private func setMarked(_ s: String) {
        let attributes: [NSAttributedString.Key: Any] = [
            .underlineStyle: NSUnderlineStyle.single.rawValue,
            .font: textView.font as Any,
            .foregroundColor: textView.textColor as Any,
        ]
        textView.setMarkedText(
            NSAttributedString(string: s, attributes: attributes),
            selectedRange: NSRange(location: (s as NSString).length, length: 0),
            replacementRange: NSRange(location: NSNotFound, length: 0)
        )
    }

    private func commitMirror() {
        if case .committed(let s)? = mirror.flush() {
            insert(s)
        }
    }

    // MARK: 커서

    private func caretScreenRect() -> CGRect {
        var actual = NSRange()
        let location = textView.selectedRange().location
        var rect = textView.firstRect(forCharacterRange: NSRange(location: location, length: 0), actualRange: &actual)
        if rect.height < 1 {
            rect = CGRect(x: panel.frame.minX + 90, y: panel.frame.maxY - panel.frame.height * 0.36 - 40, width: 0, height: 34)
        }
        return rect
    }

    private func placeCaret() {
        let screenRect = caretScreenRect()
        let windowRect = panel.convertFromScreen(screenRect)
        let local = documentView.convert(windowRect, from: nil)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        caret.position = CGPoint(x: local.minX + 1.5, y: local.midY)
        caret.bounds.size.height = max(24, local.height)
        CATransaction.commit()
    }

    private func blinkCaret(_ on: Bool) {
        if on {
            let blink = CAKeyframeAnimation(keyPath: "opacity")
            blink.values = [1, 1, 0, 0]
            blink.keyTimes = [0, 0.5, 0.55, 1]
            blink.duration = 1.0
            blink.repeatCount = .infinity
            caret.add(blink, forKey: "blink")
        } else {
            caret.removeAnimation(forKey: "blink")
        }
    }

    private func setAppearance(dark: Bool) {
        let bg = dark ? NSColor(srgbRed: 0.09, green: 0.094, blue: 0.11, alpha: 1) : NSColor(srgbRed: 0.995, green: 0.993, blue: 0.985, alpha: 1)
        let fg = dark ? NSColor(srgbRed: 0.9, green: 0.91, blue: 0.94, alpha: 1) : NSColor(srgbRed: 0.12, green: 0.12, blue: 0.14, alpha: 1)
        panel.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        panel.backgroundColor = bg
        documentView.layer?.backgroundColor = bg.cgColor
        textView.textColor = fg
        if let storage = textView.textStorage {
            storage.addAttribute(.foregroundColor, value: fg, range: NSRange(location: 0, length: storage.length))
        }
        textView.typingAttributes[.foregroundColor] = fg
        caret.backgroundColor = (dark ? NSColor(srgbRed: 0.55, green: 0.7, blue: 1, alpha: 1) : NSColor(srgbRed: 0.2, green: 0.47, blue: 0.96, alpha: 1)).cgColor
    }
}
