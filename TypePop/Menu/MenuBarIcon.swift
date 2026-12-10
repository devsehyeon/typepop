import AppKit

/// 메뉴 막대 아이콘: 앱 아이콘과 같은 굵은 T와 텍스트 커서. 템플릿 이미지라 메뉴 막대 색을 따른다.
enum MenuBarIcon {
    /// 아이콘 옆에 오늘 친 키 수를 붙인 메뉴 막대 그림. 숫자는 폭이 흔들리지 않게 고정폭 숫자로 쓴다.
    /// 템플릿 그림이라 메뉴 막대가 밝든 어둡든 시스템이 알맞은 색으로 칠한다.
    static func image(enabled: Bool, count: String?) -> NSImage {
        let icon = image(enabled: enabled)
        guard let count, !count.isEmpty else { return icon }
        let font = NSFont.monospacedDigitSystemFont(ofSize: 13, weight: .medium)
        let attributes: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.black.withAlphaComponent(enabled ? 1 : 0.45),
        ]
        let text = NSAttributedString(string: count, attributes: attributes)
        let textSize = text.size()
        let gap: CGFloat = 3
        let height = max(icon.size.height, ceil(textSize.height))
        let size = NSSize(width: icon.size.width + gap + ceil(textSize.width), height: height)
        let image = NSImage(size: size, flipped: false) { _ in
            icon.draw(in: NSRect(x: 0, y: (height - icon.size.height) / 2, width: icon.size.width, height: icon.size.height))
            // 글자 높이 가운데를 아이콘 가운데에 맞춘다.
            let y = (height - textSize.height) / 2 + 0.5
            text.draw(at: NSPoint(x: icon.size.width + gap, y: y))
            return true
        }
        image.isTemplate = true
        return image
    }

    static func image(enabled: Bool) -> NSImage {
        // 앱 아이콘(굵은 T와 오른쪽 아래의 텍스트 커서)을 메뉴 막대 크기로 옮긴 모양.
        // 비율은 앱 아이콘 그림에서 재서 그대로 줄였고, 커서만 메뉴 막대에서 보이도록 굵게 했다.
        let size = NSSize(width: 16, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setFillColor(NSColor.black.withAlphaComponent(enabled ? 1 : 0.45).cgColor)

            // T: 가로 막대 + 세로 기둥 (둘 다 모서리를 살짝 둥글게)
            let bar = CGRect(x: 0.9, y: 12.8, width: 14.2, height: 3.7)
            let stem = CGRect(x: 6.0, y: 2.4, width: 4.0, height: 11.4)
            ctx.addPath(CGPath(roundedRect: bar, cornerWidth: 1.0, cornerHeight: 1.0, transform: nil))
            ctx.addPath(CGPath(roundedRect: stem, cornerWidth: 1.0, cornerHeight: 1.0, transform: nil))
            ctx.fillPath()

            // 텍스트 커서: 기둥 오른쪽 아래, 기둥 밑보다 조금 더 내려온다.
            let caret = CGRect(x: 12.0, y: 1.3, width: 1.5, height: 4.6)
            ctx.addPath(CGPath(roundedRect: caret, cornerWidth: 0.75, cornerHeight: 0.75, transform: nil))
            ctx.fillPath()
            return true
        }
        image.isTemplate = true
        return image
    }
}
