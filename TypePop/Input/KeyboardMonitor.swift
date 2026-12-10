import AppKit
import CoreGraphics
import os

/// 키 입력을 듣기만 하는 이벤트 탭. 입력을 바꾸거나 막지 않는다.
///
/// - 콜백은 전용 스레드의 런루프에서 돌고, 키 코드·수정 키·글자 한 개만 꺼내 메인 스레드로 넘긴다.
/// - 키 내용은 어디에도 저장하거나 보내지 않는다. 날짜별 친 횟수(숫자)만 AppModel이 저장한다. 로그에는 키를 남기지 않는다.
/// - 비밀번호 칸(Secure Event Input)에서는 macOS가 아예 키를 넘겨주지 않는다.
final class KeyboardMonitor: @unchecked Sendable {
    private let log = Logger(subsystem: "dev.devsehyeon.typepop", category: "keys")
    private var tap: CFMachPort?
    private var source: CFRunLoopSource?
    private var thread: Thread?
    private var runLoop: CFRunLoop?
    private let handler: @Sendable (KeyInput) -> Void

    init(handler: @escaping @Sendable (KeyInput) -> Void) {
        self.handler = handler
    }

    var isRunning: Bool { tap != nil }

    /// 이벤트 탭을 만든다. 입력 모니터링(또는 손쉬운 사용) 권한이 없으면 false.
    @discardableResult
    func start() -> Bool {
        guard tap == nil else { return true }
        let mask: CGEventMask =
            (1 << CGEventType.keyDown.rawValue) |
            (1 << CGEventType.leftMouseDown.rawValue) |
            (1 << CGEventType.rightMouseDown.rawValue)
        guard let tap = CGEvent.tapCreate(
            tap: .cgSessionEventTap,
            place: .headInsertEventTap,
            options: .listenOnly,
            eventsOfInterest: mask,
            callback: { _, type, event, userInfo in
                guard let userInfo else { return Unmanaged.passUnretained(event) }
                let monitor = Unmanaged<KeyboardMonitor>.fromOpaque(userInfo).takeUnretainedValue()
                monitor.receive(type: type, event: event)
                return Unmanaged.passUnretained(event)
            },
            userInfo: Unmanaged.passUnretained(self).toOpaque()
        ) else {
            log.info("이벤트 탭을 만들지 못함 (권한 없음)")
            return false
        }
        self.tap = tap
        let source = CFMachPortCreateRunLoopSource(nil, tap, 0)
        self.source = source
        let thread = Thread { [weak self] in
            guard let self else { return }
            self.runLoop = CFRunLoopGetCurrent()
            CFRunLoopAddSource(CFRunLoopGetCurrent(), source, .commonModes)
            CGEvent.tapEnable(tap: tap, enable: true)
            CFRunLoopRun()
        }
        thread.name = "TypePop key tap"
        thread.qualityOfService = .userInteractive
        thread.start()
        self.thread = thread
        log.info("이벤트 탭 시작")
        return true
    }

    func stop() {
        guard let tap else { return }
        CGEvent.tapEnable(tap: tap, enable: false)
        if let runLoop, let source {
            CFRunLoopRemoveSource(runLoop, source, .commonModes)
            CFRunLoopStop(runLoop)
        }
        CFMachPortInvalidate(tap)
        self.tap = nil
        self.source = nil
        self.runLoop = nil
        self.thread = nil
        log.info("이벤트 탭 멈춤")
    }

    private func receive(type: CGEventType, event: CGEvent) {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            log.info("이벤트 탭이 꺼져서 다시 켬")
        case .keyDown:
            let flags = event.flags
            var input = KeyInput(keyCode: UInt16(event.getIntegerValueField(.keyboardEventKeycode)))
            input.shift = flags.contains(.maskShift)
            input.option = flags.contains(.maskAlternate)
            input.command = flags.contains(.maskCommand)
            input.control = flags.contains(.maskControl)
            input.isRepeat = event.getIntegerValueField(.keyboardEventAutorepeat) != 0
            var length = 0
            var buffer = [UniChar](repeating: 0, count: 4)
            event.keyboardGetUnicodeString(maxStringLength: 4, actualStringLength: &length, unicodeString: &buffer)
            input.characters = String(utf16CodeUnits: buffer, count: min(length, 4))
            handler(input)
        case .leftMouseDown, .rightMouseDown:
            var input = KeyInput(keyCode: 0)
            input.isMouseDown = true
            handler(input)
        default:
            break
        }
    }
}
