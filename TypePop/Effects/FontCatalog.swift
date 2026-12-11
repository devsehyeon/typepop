import AppKit

/// 설정의 '글꼴'에서 고를 수 있는 한글 글꼴. 모두 macOS가 내려받게 해 주는 글꼴이라 앱에 넣지 않는다.
/// 아직 없는 Mac에서는 고를 때 내려받는다 (FontDownloader).
struct FontChoice: Identifiable, Hashable {
    /// PostScript 이름. 빈 문자열이면 스타일 기본 글꼴.
    let id: String
    let title: String
}

enum FontCatalog {
    static let styleDefault = FontChoice(id: "", title: String(localized: "Style default"))

    static let all: [FontChoice] = [
        styleDefault,
        FontChoice(id: "BMJUAOTF", title: String(localized: "BM Jua")),
        FontChoice(id: "BMDoHyeon-OTF", title: String(localized: "BM Dohyeon")),
        FontChoice(id: "BMHANNAProOTF", title: String(localized: "BM Hanna Pro")),
        FontChoice(id: "BMHANNA11yrsoldOTF", title: String(localized: "BM Hanna 11yrs Old")),
        FontChoice(id: "BMHANNAAirOTF", title: String(localized: "BM Hanna Air")),
        FontChoice(id: "BMYEONSUNG-OTF", title: String(localized: "BM Yeonsung")),
        FontChoice(id: "BMKIRANGHAERANG-OTF", title: String(localized: "BM Kirang Haerang")),
        FontChoice(id: "NanumPen", title: String(localized: "Nanum Pen Script")),
        FontChoice(id: "NanumBrush", title: String(localized: "Nanum Brush Script")),
        FontChoice(id: "JCkg", title: String(localized: "GungSeo")),
        FontChoice(id: "JCfg", title: String(localized: "PilGi")),
        FontChoice(id: "JCHEadA", title: String(localized: "HeadLineA")),
        FontChoice(id: "NanumMyeongjoExtraBold", title: String(localized: "Nanum Myeongjo ExtraBold")),
        FontChoice(id: "NanumGothicExtraBold", title: String(localized: "Nanum Gothic ExtraBold")),
        FontChoice(id: "AppleSDGothicNeo-Heavy", title: String(localized: "Apple SD Gothic Neo")),
        FontChoice(id: "D2CodingBold", title: "D2Coding"),
    ]

    static func title(for id: String) -> String {
        all.first { $0.id == id }?.title ?? id
    }

    static func isInstalled(_ id: String) -> Bool {
        id.isEmpty || NSFont(name: id, size: 12) != nil
    }
}
