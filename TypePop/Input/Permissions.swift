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
        case .inputMonitoring: return "입력 모니터링"
        case .accessibility: return "손쉬운 사용"
        }
    }

    var purpose: String {
        switch self {
        case .inputMonitoring: return "어떤 키를 눌렀는지 알아야 글자를 띄울 수 있어요."
        case .accessibility: return "커서가 어디 있는지 알아야 그 옆에서 터뜨릴 수 있어요."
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
