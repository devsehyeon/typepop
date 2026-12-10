import AppKit
import SwiftUI

/// 스크린샷을 찍으려고 메뉴 창이나 안내 창을 화면 가운데에 띄운다.
/// 실제 키 입력은 듣지 않고, 설정도 바꾸지 않는다.
@MainActor
final class ShowcaseController {
    private let kind: String
    private let granted: Bool
    private var panel: NSPanel?
    private var onboarding: OnboardingWindowController?

    init(kind: String, granted: Bool) {
        self.kind = kind
        self.granted = granted
    }

    func start() {
        let model = AppModel.shared
        model.useShowcaseState(granted: granted, sampleLog: granted ? Self.sampleLog() : nil, frontAppID: "com.apple.TextEdit")
        switch kind {
        case "menubar-icon":
            saveMenuBarIconPreview()
            NSApp.terminate(nil)
        case let kind where kind.hasPrefix("settings"):
            let tab = SettingsTab(rawValue: String(kind.dropFirst("settings-".count))) ?? .general
            SettingsWindowController.shared.show(tab)
            if let window = SettingsWindowController.shared.settingsWindow { report(window) }
        case "spot":
            SpotEditor.shared.open(model: model)
            if let window = SpotEditor.shared.window { report(window) }
        case "onboarding", "onboarding-relaunch":
            let controller = OnboardingWindowController(model: model)
            controller.present()
            onboarding = controller
            if kind == "onboarding-relaunch" {
                // 창을 띄운 뒤 권한이 켜졌는데 아직 듣지 못하는 상태로 바꾼다. 줄이 늘어나도 창이 따라 커지는지 본다.
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                    model.useShowcaseState(granted: true, sampleLog: nil, frontAppID: "com.apple.TextEdit", listening: false)
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.report(controller.window) }
                }
            } else {
                report(controller.window)
            }
        default:
            // 메뉴 막대 메뉴를 레티나 화면 가운데에 펼친다. 펼쳐 있는 동안 창 번호를 알려 준다.
            let menu = StatusMenuController.shared
            menu.rebuild()
            let screen = NSScreen.screens.first(where: { $0.backingScaleFactor >= 2 }) ?? NSScreen.main
            let frame = screen?.visibleFrame ?? .zero
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
                let pid = ProcessInfo.processInfo.processIdentifier
                let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as? [[String: Any]] ?? []
                if let id = windows.first(where: { ($0[kCGWindowOwnerPID as String] as? Int32) == pid
                    && ($0[kCGWindowLayer as String] as? Int ?? 0) == Int(CGWindowLevelForKey(.popUpMenuWindow)) })?[kCGWindowNumber as String] {
                    print("SHOWCASE_WINDOW \(id)")
                    fflush(stdout)
                }
            }
            NSApp.activate(ignoringOtherApps: true)
            menu.menu.popUp(positioning: nil, at: CGPoint(x: frame.midX - 125, y: frame.midY + 100), in: nil)
        }
    }

    /// 스크린샷용 예시 기록 (지난 7일). 저장하지 않는다.
    private static func sampleLog() -> TypingLog {
        var log = TypingLog()
        let samples = [2140, 3870, 1260, 4520, 3010, 980, 3214]
        for (i, n) in samples.enumerated() {
            let day = Calendar.current.date(byAdding: .day, value: i - (samples.count - 1), to: Date())!
            log.add(n, at: day)
        }
        return log
    }

    /// 메뉴 막대 아이콘(켜짐·꺼짐)을 밝은·어두운 막대 위에 크게 그려 저장한다.
    private func saveMenuBarIconPreview() {
        let path = CommandLine.arguments.firstIndex(of: "-showcaseOut").map { CommandLine.arguments[$0 + 1] }
            ?? NSTemporaryDirectory() + "typepop-menubar-icon.png"
        let zoom: CGFloat = 8
        let cell = NSSize(width: 44, height: 24)
        let canvas = NSSize(width: cell.width * 2 * zoom, height: cell.height * 2 * zoom)
        let preview = NSImage(size: canvas, flipped: false) { _ in
            for (row, dark) in [(1, false), (0, true)] {
                for (col, enabled) in [(0, true), (1, false)] {
                    let rect = NSRect(x: CGFloat(col) * cell.width * zoom, y: CGFloat(row) * cell.height * zoom,
                                      width: cell.width * zoom, height: cell.height * zoom)
                    (dark ? NSColor(white: 0.16, alpha: 1) : NSColor(white: 0.93, alpha: 1)).setFill()
                    rect.fill()
                    let icon = MenuBarIcon.image(enabled: enabled)
                    let tinted = NSImage(size: icon.size, flipped: false) { r in
                        icon.draw(in: r)
                        (dark ? NSColor.white : NSColor.black).set()
                        r.fill(using: .sourceAtop)
                        return true
                    }
                    let size = NSSize(width: icon.size.width * zoom, height: icon.size.height * zoom)
                    tinted.draw(in: NSRect(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2,
                                           width: size.width, height: size.height))
                }
            }
            return true
        }
        if let tiff = preview.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
           let png = rep.representation(using: .png, properties: [:]) {
            try? png.write(to: URL(fileURLWithPath: path))
        }
    }

    /// 화면 녹화 도구가 창 번호로 찍을 수 있게 알려 준다.
    /// 스크린샷이 또렷하게 나오도록 레티나 화면 가운데로 옮긴다 (외부 모니터가 일반 해상도일 때).
    private func moveToRetina(_ window: NSWindow) {
        guard let screen = NSScreen.screens.first(where: { $0.backingScaleFactor >= 2 }) else { return }
        let frame = screen.visibleFrame
        window.setFrameOrigin(CGPoint(x: frame.midX - window.frame.width / 2, y: frame.midY - window.frame.height / 2))
    }

    private func report(_ window: NSWindow) {
        moveToRetina(window)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) {
            print("SHOWCASE_WINDOW \(window.windowNumber)")
            fflush(stdout)
        }
    }
}

/// 테두리 없는 창은 기본으로 키 창이 될 수 없어서 따로 허락한다.

