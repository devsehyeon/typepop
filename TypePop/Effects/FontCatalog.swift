import AppKit

/// 설정의 '글꼴'에서 고를 수 있는 한글 글꼴. 모두 macOS가 내려받게 해 주는 글꼴이라 앱에 넣지 않는다.
/// 아직 없는 Mac에서는 고를 때 내려받는다 (FontDownloader).
struct FontChoice: Identifiable, Hashable {
    /// PostScript 이름. 빈 문자열이면 스타일 기본 글꼴.
    let id: String
    let title: String
}

enum FontCatalog {
    static let styleDefault = FontChoice(id: "", title: "스타일 기본")

    static let all: [FontChoice] = [
        styleDefault,
        FontChoice(id: "BMJUAOTF", title: "배민 주아"),
        FontChoice(id: "BMDoHyeon-OTF", title: "배민 도현"),
        FontChoice(id: "BMHANNAProOTF", title: "배민 한나 Pro"),
        FontChoice(id: "BMHANNA11yrsoldOTF", title: "배민 한나 11살"),
        FontChoice(id: "BMHANNAAirOTF", title: "배민 한나 Air"),
        FontChoice(id: "BMYEONSUNG-OTF", title: "배민 연성"),
        FontChoice(id: "BMKIRANGHAERANG-OTF", title: "배민 기랑해랑"),
        FontChoice(id: "NanumPen", title: "나눔 펜"),
        FontChoice(id: "NanumBrush", title: "나눔 붓"),
        FontChoice(id: "JCkg", title: "궁서"),
        FontChoice(id: "JCfg", title: "필기"),
        FontChoice(id: "JCHEadA", title: "헤드라인"),
        FontChoice(id: "NanumMyeongjoExtraBold", title: "나눔명조 아주 굵게"),
        FontChoice(id: "NanumGothicExtraBold", title: "나눔고딕 아주 굵게"),
        FontChoice(id: "AppleSDGothicNeo-Heavy", title: "애플 SD 산돌고딕 Neo"),
        FontChoice(id: "D2CodingBold", title: "D2Coding"),
    ]

    static func title(for id: String) -> String {
        all.first { $0.id == id }?.title ?? id
    }

    static func isInstalled(_ id: String) -> Bool {
        id.isEmpty || NSFont(name: id, size: 12) != nil
    }
}
