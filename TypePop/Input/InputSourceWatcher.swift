import Carbon
import Foundation

/// 지금 입력 소스가 두벌식 한글인지 알려 준다.
@MainActor
final class InputSourceWatcher {
    private(set) var isKoreanTwoSet = false
    var onChange: () -> Void = {}
    private var observer: NSObjectProtocol?

    /// 두벌식으로 보는 입력 소스. 구름 입력기의 두벌식도 같은 자판이다.
    private static let twoSetIDs: Set<String> = [
        "com.apple.inputmethod.Korean.2SetKorean",
        "org.youknowone.inputmethod.Gureum.han2",
    ]

    init() {
        refresh()
        observer = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.refresh()
                self?.onChange()
            }
        }
    }

    func refresh() {
        guard let source = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
              let raw = TISGetInputSourceProperty(source, kTISPropertyInputSourceID) else {
            isKoreanTwoSet = false
            return
        }
        let id = Unmanaged<CFString>.fromOpaque(raw).takeUnretainedValue() as String
        isKoreanTwoSet = Self.twoSetIDs.contains(id)
    }
}
