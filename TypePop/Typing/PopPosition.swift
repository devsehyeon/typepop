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
        case .caret: return "커서 옆"
        case .bottomCenter: return "아래 가운데"
        case .bottomRight: return "오른쪽 아래"
        case .custom: return "직접"
        }
    }

    /// 설정 창에서 쓰는 긴 이름
    var longTitle: String {
        switch self {
        case .caret: return "커서 옆"
        case .bottomCenter: return "화면 아래 가운데"
        case .bottomRight: return "화면 오른쪽 아래"
        case .custom: return "직접 정한 자리"
        }
    }

    var detail: String {
        switch self {
        case .caret: return "깜빡이는 텍스트 커서 바로 위에서 튀어 올라 터져요."
        case .bottomCenter: return "한 자리에서 글자만 바뀌며 터져요. 화면 공유나 녹화할 때 좋아요."
        case .bottomRight: return "오른쪽 아래 구석에서 조용히 터져요."
        case .custom: return "작은 과녁 창을 끌어다 놓은 곳에서 터져요."
        }
    }
}
