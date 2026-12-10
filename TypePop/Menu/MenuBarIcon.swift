import AppKit

/// 메뉴 막대 아이콘: 키캡 위로 작은 별이 팡 튀는 모양. 템플릿 이미지라 메뉴 막대 색을 따른다.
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
        let size = NSSize(width: 20, height: 18)
        let image = NSImage(size: size, flipped: false) { _ in
            guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
            ctx.setLineJoin(.round)
            ctx.setLineCap(.round)
            let alpha: CGFloat = enabled ? 1 : 0.45
            ctx.setStrokeColor(NSColor.black.withAlphaComponent(alpha).cgColor)
            ctx.setFillColor(NSColor.black.withAlphaComponent(alpha).cgColor)

            // 키캡 (윗면 + 옆면)
            let cap = CGRect(x: 2, y: 1.5, width: 12, height: 10)
            ctx.addPath(CGPath(roundedRect: cap, cornerWidth: 2.6, cornerHeight: 2.6, transform: nil))
            ctx.setLineWidth(1.5)
            ctx.strokePath()
            let top = CGRect(x: 4.2, y: 4.6, width: 7.6, height: 5.2)
            ctx.addPath(CGPath(roundedRect: top, cornerWidth: 1.6, cornerHeight: 1.6, transform: nil))
            ctx.setLineWidth(1.1)
            ctx.strokePath()

            // 튀어 오르는 별
            let star = Shapes.star(points: 4, outer: 4.4, inner: 1.3, center: CGPoint(x: 15.5, y: 13.2), rotation: 0.3)
            ctx.addPath(star)
            ctx.fillPath()
            // 작은 불티 둘
            ctx.fillEllipse(in: CGRect(x: 18.2, y: 7.6, width: 1.8, height: 1.8))
            ctx.fillEllipse(in: CGRect(x: 10.6, y: 15.4, width: 1.6, height: 1.6))
            return true
        }
        image.isTemplate = true
        return image
    }
}
