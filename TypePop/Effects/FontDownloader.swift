import AppKit
import CoreText

/// 스타일 기본 글꼴(배달의민족 주아·도현, D2Coding, 나눔명조)은 macOS가 필요할 때 내려받는 시스템 글꼴이다.
/// 아직 받지 않은 Mac이면 처음 켤 때 받아 두고, 다 받으면 글자 그림을 다시 만든다.
/// 받기 전까지는 시스템 글꼴로 대신 그린다.
enum FontDownloader {
    static let names = ["BMJUAOTF", "BMDoHyeon-OTF", "D2CodingBold", "NanumMyeongjoExtraBold"]

    static func ensure(_ wanted: [String] = names, onReady: @escaping @MainActor () -> Void) {
        let missing = wanted.filter { !$0.isEmpty && NSFont(name: $0, size: 12) == nil }
        guard !missing.isEmpty else { return }
        let descriptors = missing.map { CTFontDescriptorCreateWithNameAndSize($0 as CFString, 12) } as CFArray
        CTFontDescriptorMatchFontDescriptorsWithProgressHandler(descriptors, nil) { state, _ in
            if state == .didFinish {
                DispatchQueue.main.async { MainActor.assumeIsolated { onReady() } }
            }
            return true
        }
    }
}
