import AppKit
import CoreText

/// 화면에 띄울 그림 한 장. 글자, 불꽃, 고리 같은 것을 미리 비트맵으로 구워 둔다.
/// 그림자·빛 번짐을 레이어 속성으로 주면 프레임마다 다시 계산해서 느려지므로 전부 그림에 넣는다.
struct Sprite {
    let image: CGImage
    /// 기준 크기(포인트). 레이어 bounds는 이 크기에 배율을 곱해서 쓴다.
    let size: CGSize
    /// 그림 가장자리의 빛 번짐·외곽선 여백을 뺀 글자 몸통 크기 (조각 낼 때 쓴다).
    var body: CGSize = .zero
    /// 픽셀 아트처럼 확대할 때 뭉개지지 않게 해야 하는 그림.
    var pixelated = false
    /// 픽셀 아트 글자를 이루는 칸 (조각으로 터뜨릴 때 쓴다). 좌표는 왼쪽 아래 기준.
    var cells: [PixelCell] = []
    var cellGrid: (w: Int, h: Int) = (0, 0)
    /// 글자 몸통 안쪽의 점들 (그림 가운데 기준, 포인트). 금가루·물방울이 글자 모양에서 흩어지게 할 때 쓴다.
    var samples: [CGPoint] = []
    /// 글자 모양만 꽉 채운 그림 (빛이 글자 밖으로 새지 않게 가릴 때 쓴다).
    var mask: CGImage?
}

struct PixelCell {
    let x: Int
    let y: Int
    let color: CGColor
}

enum GlyphArt {
    /// 글자 외곽선을 하나의 경로로 만든다. 기준선이 y = 0.
    static func path(for text: String, font: CTFont) -> CGPath {
        let attributed = NSAttributedString(string: text, attributes: [.font: font])
        let line = CTLineCreateWithAttributedString(attributed)
        let path = CGMutablePath()
        let runs = CTLineGetGlyphRuns(line) as? [CTRun] ?? []
        for run in runs {
            let attributes = CTRunGetAttributes(run) as NSDictionary
            guard let runFontValue = attributes[kCTFontAttributeName] else { continue }
            let runFont = runFontValue as! CTFont
            let count = CTRunGetGlyphCount(run)
            var glyphs = [CGGlyph](repeating: 0, count: count)
            var positions = [CGPoint](repeating: .zero, count: count)
            CTRunGetGlyphs(run, CFRange(location: 0, length: 0), &glyphs)
            CTRunGetPositions(run, CFRange(location: 0, length: 0), &positions)
            for i in 0..<count {
                guard let glyphPath = CTFontCreatePathForGlyph(runFont, glyphs[i], nil) else { continue }
                path.addPath(glyphPath, transform: CGAffineTransform(translationX: positions[i].x, y: positions[i].y))
            }
        }
        return path
    }

    /// 경로를 그릴 수 없는 글자(이모지 등)일 때 쓰는 대체 경로: 둥근 점.
    static func safePath(for text: String, font: CTFont) -> CGPath {
        let p = path(for: text, font: font)
        if p.isEmpty || p.boundingBoxOfPath.isNull || p.boundingBoxOfPath.width < 1 {
            let size = CTFontGetSize(font) * 0.35
            return CGPath(ellipseIn: CGRect(x: 0, y: size * 0.6, width: size, height: size), transform: nil)
        }
        return p
    }

    /// 경로 안쪽에서 고르게 흩어진 점을 뽑는다. center를 원점으로 옮긴 좌표.
    static func samples(in path: CGPath, count: Int, center: CGPoint) -> [CGPoint] {
        let bb = path.boundingBoxOfPath
        guard bb.width > 0, bb.height > 0 else { return [] }
        var points: [CGPoint] = []
        var tries = 0
        while points.count < count && tries < count * 40 {
            tries += 1
            let p = CGPoint(x: CGFloat.random(in: bb.minX...bb.maxX), y: CGFloat.random(in: bb.minY...bb.maxY))
            if path.contains(p) { points.append(CGPoint(x: p.x - center.x, y: p.y - center.y)) }
        }
        return points
    }

    static func font(named name: String, size: CGFloat, fallback weight: NSFont.Weight = .black) -> CTFont {
        if let f = NSFont(name: name, size: size) { return f as CTFont }
        return NSFont.systemFont(ofSize: size, weight: weight) as CTFont
    }

    /// 투명 비트맵에 그림을 그린다. 좌표계는 왼쪽 아래가 원점, 단위는 포인트.
    static func render(size: CGSize, scale: CGFloat = 2, antialias: Bool = true, _ draw: (CGContext) -> Void) -> CGImage {
        let w = max(1, Int(ceil(size.width * scale)))
        let h = max(1, Int(ceil(size.height * scale)))
        let ctx = CGContext(
            data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        ctx.scaleBy(x: scale, y: scale)
        ctx.setShouldAntialias(antialias)
        ctx.setAllowsAntialiasing(antialias)
        draw(ctx)
        return ctx.makeImage()!
    }
}

// MARK: - 색

extension CGColor {
    static func hex(_ value: UInt32, alpha: CGFloat = 1) -> CGColor {
        CGColor(
            srgbRed: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: alpha
        )
    }

    func mixed(with other: CGColor, _ t: CGFloat) -> CGColor {
        let a = converted(to: CGColorSpace(name: CGColorSpace.sRGB)!, intent: .defaultIntent, options: nil)?.components ?? [0, 0, 0, 1]
        let b = other.converted(to: CGColorSpace(name: CGColorSpace.sRGB)!, intent: .defaultIntent, options: nil)?.components ?? [0, 0, 0, 1]
        func c(_ i: Int) -> CGFloat { a[min(i, a.count - 1)] * (1 - t) + b[min(i, b.count - 1)] * t }
        return CGColor(srgbRed: c(0), green: c(1), blue: c(2), alpha: c(3))
    }

    func withAlpha(_ alpha: CGFloat) -> CGColor { copy(alpha: alpha) ?? self }

    static let white = CGColor(gray: 1, alpha: 1)
    static let black = CGColor(gray: 0, alpha: 1)
}

// MARK: - 그림 캐시

/// 같은 글자·색 조합은 한 번만 굽는다. 입력한 글자 자체는 저장하지 않도록 개수를 작게 유지하고,
/// 앱을 끄거나 효과를 끄면 비운다.
final class SpriteCache {
    private var store: [String: Sprite] = [:]
    private var order: [String] = []
    private let limit: Int

    init(limit: Int = 160) { self.limit = limit }

    func sprite(_ key: String, make: () -> Sprite) -> Sprite {
        if let hit = store[key] { return hit }
        let made = make()
        store[key] = made
        order.append(key)
        if order.count > limit {
            let drop = order.removeFirst()
            store[drop] = nil
        }
        return made
    }

    func removeAll() {
        store.removeAll()
        order.removeAll()
    }
}
