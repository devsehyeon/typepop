import AppKit
import SwiftUI
import os

private let appLog = Logger(subsystem: "dev.devsehyeon.typepop", category: "app")

@main
struct TypePopApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // 메뉴 막대 아이콘과 메뉴는 StatusMenuController(AppKit)가 직접 만든다.
        // SwiftUI 앱은 장면이 하나는 있어야 해서, 보이지 않는 자리만 둔다.
        MenuBarExtra("TypePop", isInserted: .constant(false)) {
            EmptyView()
        }
    }
}

/// 실행 인자. 데모는 시안과 시연 영상을 만들 때만 쓴다.
struct LaunchOptions {
    var demoStyle: PopStyleID?
    var demoFrame: CGRect?
    var demoScript: String?
    var demoQuit = false
    /// 스크린샷용: menu 또는 onboarding
    var showcase: String?
    var showcaseGranted = true

    var isDemo: Bool { demoStyle != nil || showcase != nil }

    static let current: LaunchOptions = {
        // UserDefaults는 "{"로 시작하는 값을 plist로 읽어 버려서 실행 인자를 직접 읽는다.
        let args = CommandLine.arguments
        func value(_ name: String) -> String? {
            guard let i = args.firstIndex(of: "-" + name), i + 1 < args.count else { return nil }
            return args[i + 1]
        }
        var options = LaunchOptions()
        if let style = value("demo") {
            options.demoStyle = PopStyleID(rawValue: style) ?? .sticker
        }
        if let frame = value("demoFrame") {
            let n = frame.split(separator: ",").compactMap { Double($0) }
            if n.count == 4 { options.demoFrame = CGRect(x: n[0], y: n[1], width: n[2], height: n[3]) }
        }
        options.demoScript = value("demoScript")
        options.demoQuit = value("demoQuit") == "YES"
        options.showcase = value("showcase")
        options.showcaseGranted = value("showcaseGranted") != "NO"
        return options
    }()
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var demo: DemoController?
    private var showcase: ShowcaseController?
    private var onboarding: OnboardingWindowController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        let options = LaunchOptions.current
        let model = AppModel.shared
        if let kind = options.showcase {
            showcase = ShowcaseController(kind: kind, granted: options.showcaseGranted)
            showcase?.start()
            return
        }
        if let style = options.demoStyle {
            // 데모의 스타일은 설정에 저장하지 않는다.
            model.useStyleForDemo(style)
            demo = DemoController(model: model, options: options)
            demo?.start()
            return
        }
        StatusMenuController.shared.install()
        model.startListening()
        Updates.shared.start()
        let granted = Permission.allCases.map { "\($0.title)=\($0.isGranted)" }.joined(separator: ", ")
        appLog.info("시작: \(granted, privacy: .public), 듣는 중=\(model.isListening)")
        if !model.allPermissionsGranted {
            showOnboarding()
        }
    }

    func showOnboarding() {
        if onboarding == nil {
            onboarding = OnboardingWindowController(model: AppModel.shared)
        }
        onboarding?.present()
    }
}
