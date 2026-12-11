import AppKit
import ApplicationServices
import CoreGraphics

/// 이 앱이 쓰는 두 권한. 둘 다 사용자가 시스템 설정에서 직접 켠다.
enum Permission: CaseIterable, Identifiable {
    /// 키 입력을 듣는다.
    case inputMonitoring
    /// 커서 위치를 읽는다.
    case accessibility

    var id: Self { self }

    var title: String {
        switch self {
        case .inputMonitoring: return String(localized: "Input Monitoring")
        case .accessibility: return String(localized: "Accessibility")
        }
    }

    var purpose: String {
        switch self {
        case .inputMonitoring: return String(localized: "TypePop needs to know which key you pressed to show the letter.")
        case .accessibility: return String(localized: "TypePop needs to know where the cursor is to pop letters next to it.")
        }
    }

    /// 앱이 목록에 스스로 올라가지 못할 때 직접 추가하는 법.
    /// 최근 macOS는 입력 모니터링 요청을 받아도 목록에 앱을 보여 주지 않아서, 목록 아래 +로 직접 넣어야 한다.
    /// (손쉬운 사용은 요청하면 목록에 올라온다.)
    var addByHandHint: String? {
        switch self {
        case .inputMonitoring: return String(localized: "If TypePop isn’t in the list, click the + button below it and choose TypePop from Applications.")
        case .accessibility: return nil
        }
    }

    var isGranted: Bool {
        switch self {
        case .inputMonitoring: return CGPreflightListenEventAccess()
        case .accessibility: return AXIsProcessTrusted()
        }
    }

    /// 시스템에 권한 목록에 이 앱을 올려 달라고 부탁한다 (켜는 건 사용자).
    func request() {
        switch self {
        case .inputMonitoring:
            _ = CGRequestListenEventAccess()
        case .accessibility:
            let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
            _ = AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
        }
    }

    /// 시스템 설정 › 개인정보 보호 및 보안 › (해당 항목) 을 연다.
    func openSettings() {
        let anchor: String
        switch self {
        case .inputMonitoring: anchor = "Privacy_ListenEvent"
        case .accessibility: anchor = "Privacy_Accessibility"
        }
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?\(anchor)") {
            NSWorkspace.shared.open(url)
        }
    }
}
