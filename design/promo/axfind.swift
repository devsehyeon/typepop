// 소개 영상 녹화를 돕는 작은 도구 (접근성 API). AppleScript 자동화 권한 없이 창과 입력칸을 다룬다.
//   axfind front                      맨 앞 앱의 번들 ID
//   axfind window <bundle> x,y,w,h    그 앱의 맨 앞 창을 옮기고 크기를 바꾼다 (왼쪽 위 원점, pt)
//   axfind field <bundle> [n]         그 앱 맨 앞 창의 웹 페이지에서 n번째(0부터) 입력칸 가운데 좌표 "x,y"
//   axfind focused-field <bundle>     지금 입력칸에 커서가 있으면 0으로 끝난다
//   axfind value <bundle>             지금 커서가 있는 입력칸의 글
//   axfind caret <bundle>             지금 입력칸의 커서 자리 "x,y,w,h" (TypePop처럼 선택 범위의 화면 사각형을 묻는다)
//   axfind dialog <bundle>            맨 앞 창에 확인 창(시트)이 떠 있으면 0으로 끝난다
//   axfind close <bundle>             맨 앞 창의 닫기 단추를 누른다 (키 입력 없이)
//   axfind press <bundle> <제목>      그 앱 창 안에서 제목이 이렇게 시작하는 단추를 누른다
//   axfind menu <bundle> <제목>       메뉴 막대에서 제목이 이렇게 시작하는 메뉴 항목을 누른다
//   axfind menubar                    TypePop 메뉴 막대 항목 자리 "x,y,w,h"
//   axfind top x,y                    그 점에서 맨 위에 있는 보통 창의 앱 번들 ID (왼쪽 위 원점, pt)
//   axfind input                      지금 입력기 ID
//   axfind select <id>                입력기를 바꾼다
import AppKit
import Carbon

let args = Array(CommandLine.arguments.dropFirst())

func app(_ bundle: String) -> AXUIElement? {
    guard let pid = NSRunningApplication.runningApplications(withBundleIdentifier: bundle).first?.processIdentifier else { return nil }
    return AXUIElementCreateApplication(pid)
}

func attr(_ e: AXUIElement, _ name: String) -> CFTypeRef? {
    var v: CFTypeRef?
    return AXUIElementCopyAttributeValue(e, name as CFString, &v) == .success ? v : nil
}

func frame(_ e: AXUIElement) -> CGRect? {
    guard let p = attr(e, kAXPositionAttribute), let s = attr(e, kAXSizeAttribute) else { return nil }
    var point = CGPoint.zero, size = CGSize.zero
    AXValueGetValue(p as! AXValue, .cgPoint, &point)
    AXValueGetValue(s as! AXValue, .cgSize, &size)
    return CGRect(origin: point, size: size)
}

func frontWindow(_ bundle: String) -> AXUIElement? {
    guard let a = app(bundle) else { return nil }
    if let w = attr(a, kAXFocusedWindowAttribute) { return (w as! AXUIElement) }
    return (attr(a, kAXWindowsAttribute) as? [AXUIElement])?.first
}

let fieldRoles: Set<String> = ["AXTextField", "AXTextArea", "AXComboBox", "AXSearchField"]

/// 웹 페이지(AXWebArea) 안의 입력칸을 문서 순서대로 모은다.
func fields(in e: AXUIElement, insideWeb: Bool = false, depth: Int = 0, into out: inout [AXUIElement]) {
    guard depth < 40 else { return }
    let role = attr(e, kAXRoleAttribute) as? String ?? ""
    let web = insideWeb || role == "AXWebArea"
    if web, fieldRoles.contains(role) {
        out.append(e)
        return
    }
    for child in (attr(e, kAXChildrenAttribute) as? [AXUIElement]) ?? [] {
        fields(in: child, insideWeb: web, depth: depth + 1, into: &out)
    }
}

func inputID() -> String {
    let s = TISCopyCurrentKeyboardInputSource().takeRetainedValue()
    return Unmanaged<CFString>.fromOpaque(TISGetInputSourceProperty(s, kTISPropertyInputSourceID)).takeUnretainedValue() as String
}

func find(_ e: AXUIElement, role: String, title: String, depth: Int = 0) -> AXUIElement? {
    guard depth < 14 else { return nil }
    if attr(e, kAXRoleAttribute) as? String == role, (attr(e, kAXTitleAttribute) as? String)?.hasPrefix(title) == true { return e }
    for c in (attr(e, kAXChildrenAttribute) as? [AXUIElement]) ?? [] {
        if let f = find(c, role: role, title: title, depth: depth + 1) { return f }
    }
    return nil
}

func press(_ e: AXUIElement?) -> Never {
    guard let e else { exit(1) }
    exit(AXUIElementPerformAction(e, kAXPressAction as CFString) == .success ? 0 : 1)
}

switch args.first {
case "front":
    print(NSWorkspace.shared.frontmostApplication?.bundleIdentifier ?? "")
case "window":
    let n = args[2].split(separator: ",").compactMap { Double($0) }
    guard let w = frontWindow(args[1]) else { print("창 없음"); exit(1) }
    var p = CGPoint(x: n[0], y: n[1]), s = CGSize(width: n[2], height: n[3])
    AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &p)!)
    AXUIElementSetAttributeValue(w, kAXSizeAttribute as CFString, AXValueCreate(.cgSize, &s)!)
    AXUIElementSetAttributeValue(w, kAXPositionAttribute as CFString, AXValueCreate(.cgPoint, &p)!)
    print(frame(w).map { "\($0)" } ?? "?")
case "field":
    guard let w = frontWindow(args[1]) else { print("창 없음"); exit(1) }
    var found: [AXUIElement] = []
    fields(in: w, into: &found)
    let index = args.count > 2 ? Int(args[2]) ?? 0 : 0
    guard index < found.count, let f = frame(found[index]) else { print("입력칸 없음 (\(found.count)개)"); exit(1) }
    print("\(Int(f.midX)),\(Int(f.midY))")
case "focused-field":
    guard let a = app(args[1]), let e = attr(a, kAXFocusedUIElementAttribute) else { exit(1) }
    let role = attr(e as! AXUIElement, kAXRoleAttribute) as? String ?? ""
    exit(fieldRoles.contains(role) ? 0 : 1)
case "value":
    guard let a = app(args[1]), let e = attr(a, kAXFocusedUIElementAttribute) else { print(""); exit(1) }
    print(attr(e as! AXUIElement, kAXValueAttribute) as? String ?? "")
case "caret":
    guard let a = app(args[1]), let f = attr(a, kAXFocusedUIElementAttribute) else { exit(1) }
    let e = f as! AXUIElement
    guard let range = attr(e, kAXSelectedTextRangeAttribute) else { exit(1) }
    var bounds: CFTypeRef?
    guard AXUIElementCopyParameterizedAttributeValue(e, kAXBoundsForRangeParameterizedAttribute as CFString, range, &bounds) == .success,
          let b = bounds else { exit(1) }
    var r = CGRect.zero
    AXValueGetValue(b as! AXValue, .cgRect, &r)
    print("\(r.minX),\(r.minY),\(r.width),\(r.height)")
case "dialog":
    guard let w = frontWindow(args[1]) else { exit(1) }
    let sub = attr(w, kAXSubroleAttribute) as? String ?? ""
    let sheet = ((attr(w, kAXChildrenAttribute) as? [AXUIElement]) ?? []).contains { attr($0, kAXRoleAttribute) as? String == "AXSheet" }
    exit(sheet || sub == "AXDialog" || sub == "AXSystemDialog" ? 0 : 1)
case "close":
    press(frontWindow(args[1]).flatMap { attr($0, kAXCloseButtonAttribute) }.map { $0 as! AXUIElement })
case "press":
    press(app(args[1]).flatMap { find($0, role: "AXButton", title: args[2]) })
case "menu":
    press(app(args[1]).flatMap { attr($0, kAXMenuBarAttribute) }.flatMap { find($0 as! AXUIElement, role: "AXMenuItem", title: args[2]) })
case "menubar":
    guard let a = app("dev.devsehyeon.typepop"), let bar = attr(a, "AXExtrasMenuBar"),
          let item = (attr(bar as! AXUIElement, kAXChildrenAttribute) as? [AXUIElement])?.first, let f = frame(item) else { exit(1) }
    print("\(f.minX),\(f.minY),\(f.width),\(f.height)")
case "top":
    let n = args[1].split(separator: ",").compactMap { Double($0) }
    let point = CGPoint(x: n[0], y: n[1])
    let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
    for w in list where (w[kCGWindowLayer as String] as? Int) == 0 {
        guard let b = w[kCGWindowBounds as String] as? NSDictionary, let r = CGRect(dictionaryRepresentation: b), r.contains(point) else { continue }
        // 앱 이름은 언어에 따라 바뀌어서(터미널/Terminal) 번들 ID로 알려 준다.
        let pid = w[kCGWindowOwnerPID as String] as? pid_t ?? 0
        print(NSRunningApplication(processIdentifier: pid)?.bundleIdentifier ?? "?")
        exit(0)
    }
    exit(1)
case "input":
    print(inputID())
case "select":
    let list = TISCreateInputSourceList([kTISPropertyInputSourceID as String: args[1]] as CFDictionary, false).takeRetainedValue() as! [TISInputSource]
    if let s = list.first { TISSelectInputSource(s) }
default:
    print("사용: axfind front | window | field | focused-field | menubar | input | select")
    exit(2)
}
