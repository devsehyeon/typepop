import AppKit
import ApplicationServices
import Carbon

/// 손쉬운 사용 API로 지금 글자를 치고 있는 자리(커서)를 찾는다.
///
/// 포커스된 입력란 → 선택 범위 → 그 범위의 화면 사각형 순서로 묻는다. 글자 내용은 읽지 않는다.
/// 다른 앱에 묻는 일이라 잠깐 걸릴 수 있어서 전용 큐에서 하고, 오래 걸리면 기다리지 않는다.
final class CaretLocator: @unchecked Sendable {
    private let queue = DispatchQueue(label: "dev.devsehyeon.typepop.caret", qos: .userInteractive)
    private let systemWide = AXUIElementCreateSystemWide()
    /// 커서를 알려 주지 않는 앱은 잠깐 묻지 않는다 (매번 기다리지 않게).
    private var silentApps: [pid_t: CFTimeInterval] = [:]
    /// AXManualAccessibility를 이미 켜 본 앱.
    private var nudgedApps: Set<pid_t> = []

    init() {
        AXUIElementSetMessagingTimeout(systemWide, 0.06)
    }

    func locate(_ completion: @escaping @MainActor (CaretInfo) -> Void) {
        queue.async { [self] in
            let info = self.query()
            DispatchQueue.main.async { completion(info) }
        }
    }

    // MARK: 손쉬운 사용 API

    private func query() -> CaretInfo {
        var info = CaretInfo()
        if IsSecureEventInputEnabled() {
            info.secure = true
            return info
        }
        guard let app = copyElement(systemWide, kAXFocusedApplicationAttribute) else {
            // 손쉬운 사용 권한이 없으면 창 목록에서 맨 앞 창으로 화면만 고른다.
            info.windowFrame = frontWindowFrame(pid: nil)
            return info
        }
        AXUIElementSetMessagingTimeout(app, 0.06)
        var pid: pid_t = 0
        AXUIElementGetPid(app, &pid)
        nudgeIfNeeded(app, pid: pid)

        if let window = copyElement(app, kAXFocusedWindowAttribute) {
            info.windowFrame = frame(of: window)
        }
        if info.windowFrame == nil {
            info.windowFrame = frontWindowFrame(pid: pid)
        }
        let now = CACurrentMediaTime()
        if let until = silentApps[pid], until > now { return info }

        guard let element = copyElement(app, kAXFocusedUIElementAttribute) else {
            silentApps[pid] = now + 1.5
            return info
        }
        if let subrole = copyString(element, kAXSubroleAttribute), subrole == (kAXSecureTextFieldSubrole as String) {
            info.secure = true
            return info
        }
        if let rect = caretRect(in: element) {
            info.rect = rect
            silentApps[pid] = nil
        } else {
            silentApps[pid] = now + 1.5
        }
        return info
    }

    /// 선택 범위의 화면 위치. 길이 0 범위를 먼저 묻고, 안 되면 커서 앞 글자의 오른쪽 끝을 쓴다.
    private func caretRect(in element: AXUIElement) -> CGRect? {
        guard let rangeValue = copyValue(element, kAXSelectedTextRangeAttribute) else { return nil }
        var range = CFRange()
        guard AXValueGetValue(rangeValue as! AXValue, .cfRange, &range) else { return nil }
        let location = range.location + range.length

        if let r = bounds(element, CFRange(location: location, length: 0)), r.height > 2 {
            return toCocoa(CGRect(x: r.minX, y: r.minY, width: 0, height: r.height))
        }
        if location > 0, let prev = bounds(element, CFRange(location: location - 1, length: 1)), prev.height > 2 {
            if prev.width < 0.5, let next = bounds(element, CFRange(location: location, length: 1)), next.height > 2 {
                // 줄바꿈 바로 뒤: 다음 줄의 첫 글자 왼쪽
                return toCocoa(CGRect(x: next.minX, y: next.minY, width: 0, height: next.height))
            }
            return toCocoa(CGRect(x: prev.maxX, y: prev.minY, width: 0, height: prev.height))
        }
        if let next = bounds(element, CFRange(location: location, length: 1)), next.height > 2 {
            return toCocoa(CGRect(x: next.minX, y: next.minY, width: 0, height: next.height))
        }
        return nil
    }

    private func bounds(_ element: AXUIElement, _ range: CFRange) -> CGRect? {
        var r = range
        guard let value = AXValueCreate(.cfRange, &r) else { return nil }
        var out: CFTypeRef?
        let err = AXUIElementCopyParameterizedAttributeValue(element, kAXBoundsForRangeParameterizedAttribute as CFString, value, &out)
        guard err == .success, let out, CFGetTypeID(out) == AXValueGetTypeID() else { return nil }
        var rect = CGRect.zero
        guard AXValueGetValue(out as! AXValue, .cgRect, &rect) else { return nil }
        // 엉뚱한 값 걸러내기
        guard rect.height < 400, rect.width < 3000, !(rect.origin == .zero && rect.size == .zero) else { return nil }
        return rect
    }

    private func frame(of element: AXUIElement) -> CGRect? {
        guard let posValue = copyValue(element, kAXPositionAttribute),
              let sizeValue = copyValue(element, kAXSizeAttribute) else { return nil }
        var pos = CGPoint.zero
        var size = CGSize.zero
        AXValueGetValue(posValue as! AXValue, .cgPoint, &pos)
        AXValueGetValue(sizeValue as! AXValue, .cgSize, &size)
        return toCocoa(CGRect(origin: pos, size: size))
    }

    /// 창 목록(앞에서 뒤 순서)에서 그 앱의, 앱을 모르면 맨 앞의 보통 창 사각형을 찾는다.
    /// 위치와 크기만 읽는다. 창 제목이나 내용은 읽지 않는다.
    private func frontWindowFrame(pid: pid_t?) -> CGRect? {
        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let list = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else { return nil }
        let me = ProcessInfo.processInfo.processIdentifier
        for window in list {
            guard let owner = window[kCGWindowOwnerPID as String] as? pid_t, owner != me,
                  (window[kCGWindowLayer as String] as? Int) == 0,
                  let bounds = window[kCGWindowBounds as String],
                  let rect = CGRect(dictionaryRepresentation: bounds as! CFDictionary),
                  rect.width > 80, rect.height > 60 else { continue }
            if let pid, owner != pid { continue }
            return toCocoa(rect)
        }
        return nil
    }

    /// Chrome·Electron 앱은 손쉬운 사용 트리를 꺼 둔다. 켜 달라고 한 번 부탁한다.
    private func nudgeIfNeeded(_ app: AXUIElement, pid: pid_t) {
        guard !nudgedApps.contains(pid) else { return }
        nudgedApps.insert(pid)
        AXUIElementSetAttributeValue(app, "AXManualAccessibility" as CFString, kCFBooleanTrue)
    }

    // MARK: 도우미

    private func copyValue(_ element: AXUIElement, _ attribute: String) -> CFTypeRef? {
        var value: CFTypeRef?
        guard AXUIElementCopyAttributeValue(element, attribute as CFString, &value) == .success else { return nil }
        return value
    }

    private func copyElement(_ element: AXUIElement, _ attribute: String) -> AXUIElement? {
        guard let value = copyValue(element, attribute), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    private func copyString(_ element: AXUIElement, _ attribute: String) -> String? {
        copyValue(element, attribute) as? String
    }

    /// 손쉬운 사용 좌표(주 화면 왼쪽 위 원점, 아래로 증가) → 코코아 좌표(왼쪽 아래 원점, 위로 증가).
    private func toCocoa(_ rect: CGRect) -> CGRect {
        let primaryHeight = NSScreen.screens.first?.frame.height ?? 0
        return CGRect(x: rect.minX, y: primaryHeight - rect.maxY, width: rect.width, height: rect.height)
    }
}
