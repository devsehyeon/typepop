import Foundation

/// 글자가 터지는 자리. 메뉴에서 고르고, 다시 켜도 유지된다.
enum PopPosition: String, CaseIterable, Identifiable {
    /// 커서 옆 (기본). 커서를 못 찾는 앱에서는 화면 아래 가운데.
    case caret
    /// 치고 있는 앱 창이 있는 화면의 아래 가운데.
    case bottomCenter
    /// 치고 있는 앱 창이 있는 화면의 오른쪽 아래.
    case bottomRight
    /// 사용자가 끌어다 놓은 자리. 화면에서 차지하는 비율로 저장해, 치고 있는 앱 창이 있는 화면에 같은 비율로 놓는다.
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .caret: return String(localized: "Next to cursor")
        case .bottomCenter: return String(localized: "Bottom center")
        case .bottomRight: return String(localized: "Bottom right")
        case .custom: return String(localized: "Custom")
        }
    }

    /// 설정 창에서 쓰는 긴 이름
    var longTitle: String {
        switch self {
        case .caret: return String(localized: "Next to cursor")
        case .bottomCenter: return String(localized: "Bottom center of screen")
        case .bottomRight: return String(localized: "Bottom right of screen")
        case .custom: return String(localized: "Custom spot")
        }
    }

    var detail: String {
        switch self {
        case .caret: return String(localized: "Pops up and bursts right above the blinking text cursor.")
        case .bottomCenter: return String(localized: "Letters swap in one spot as they burst. Great for screen sharing and recording.")
        case .bottomRight: return String(localized: "Pops quietly in the bottom-right corner.")
        case .custom: return String(localized: "Pops wherever you drag the little target window.")
        }
    }
}
