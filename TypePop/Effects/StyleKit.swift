import AppKit
import QuartzCore

/// 스타일들이 같이 쓰는 도구. 각 스타일은 이 클래스를 물려받아 그림과 터지는 모양만 정한다.
@MainActor
class StyleKit {
    /// 스타일이 정한 색 (차가운 색 → 뜨거운 색)
    let basePalette: [CGColor]
    /// 실제로 쓰는 색. 설정의 '색'에 따라 basePalette를 바꾼다.
    private(set) var palette: [CGColor]
    /// 설정의 '색'
    var colorMode: GlyphColor = .style {
        didSet {
            guard colorMode != oldValue else { return }
            palette = colorMode.palette(base: basePalette)
            glyphCache.removeAll()
            shapeCache.removeAll()
        }
    }
    /// 설정의 '글꼴'. nil이면 스타일 기본 글꼴.
    var fontOverride: String? {
        didSet { if fontOverride != oldValue { glyphCache.removeAll() } }
    }
    /// 입력한 글자로 만든 그림. 잠깐 쉬면 비운다 (입력 내용을 오래 들고 있지 않는다).
    let glyphCache = SpriteCache(limit: 120)
    /// 불꽃·색종이 같은 모양 그림. 글자와 상관없어서 계속 둔다.
    let shapeCache = SpriteCache(limit: 400)

    init(palette: [CGColor]) {
        self.basePalette = palette
        self.palette = palette
    }

    func color(_ tone: Int) -> CGColor { palette[max(0, min(palette.count - 1, tone))] }

    /// 열기 0이면 차가운 색(앞쪽) 사이에서, 1이면 뜨거운 색(뒤쪽) 사이에서 고른다.
    func rampTone(heat: CGFloat, spread: Int = 2) -> Int {
        if colorMode == .rainbow { return randomTone() }
        let hotStart = CGFloat(palette.count - 1 - spread)
        let index = Int((heat * hotStart).rounded()) + Int.random(in: 0...spread)
        return min(palette.count - 1, max(0, index))
    }

    func randomTone() -> Int { Int.random(in: 0..<palette.count) }

    /// 가까운 색 단계 하나 (끝을 넘어 반대쪽 색으로 넘어가지 않는다).
    func nearTone(_ tone: Int, spread: Int = 1) -> Int {
        max(0, min(palette.count - 1, tone + Int.random(in: -spread...spread)))
    }

    func clearCaches() { glyphCache.removeAll() }

    // MARK: 낱말 띄우기 (엔터의 "팡!", 콤보 배지)

    /// 낱말을 커서에서 튀어 올려 잠깐 보여 준다. 터지는 모양은 호출한 쪽이 정한다.
    func popWord(
        _ sprite: Sprite, at origin: CGPoint, rise: CGFloat, scale: CGFloat,
        hold: CFTimeInterval, tilt: CGFloat, ctx: FXContext, entrance: GlyphEntrance = .bouncy
    ) -> (node: GlyphNode, top: CGPoint) {
        let node = GlyphNode(sprite: sprite, scale: scale, tilt: tilt)
        ctx.container.addSublayer(node.holder)
        let to = origin.offset(0, rise)
        let top = to.offset(0, 10)
        node.popIn(from: origin, to: to, drift: 10, rise: 0.24, hold: hold, base: ctx.base, entrance: entrance)
        return (node, top)
    }

    /// 글자 레이어를 부풀렸다가 사라지게 한다.
    func vanish(_ glyph: CALayer, scales: [CGFloat], duration: CFTimeInterval, ctx: FXContext, discrete: Bool = false) {
        let scale = CAKeyframeAnimation(keyPath: "transform.scale")
        scale.values = scales
        let fade: CAKeyframeAnimation
        if discrete {
            fade = FX.steps("opacity", [1, 0], times: [0, 0.01])
        } else {
            fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [1, 1, 0]
            fade.keyTimes = [0, 0.4, 1]
        }
        let group = CAAnimationGroup()
        group.animations = [scale, fade]
        group.duration = duration
        group.beginTime = ctx.base + ctx.delay
        group.fillMode = .forwards
        group.isRemovedOnCompletion = false
        group.timingFunction = CAMediaTimingFunction(name: .easeOut)
        glyph.add(group, forKey: "vanish")
    }

    /// 글자 그림을 격자로 잘라 조각을 흩뿌린다.
    func shatter(
        _ sprite: Sprite, at center: CGPoint, scale: CGFloat, grid: (Int, Int), ctx: FXContext,
        speed: ClosedRange<CGFloat>, gravity: CGFloat, duration: ClosedRange<CFTimeInterval>, spin: CGFloat
    ) {
        let (cols, rows) = grid
        let w = sprite.size.width * scale
        let h = sprite.size.height * scale
        // 빛 번짐 여백을 빼고 글자 몸통만 자른다.
        let bodyW = (sprite.body.width > 0 ? sprite.body.width : sprite.size.width) / sprite.size.width
        let bodyH = (sprite.body.height > 0 ? sprite.body.height : sprite.size.height) / sprite.size.height
        let x0 = (1 - bodyW) / 2
        let y0 = (1 - bodyH) / 2
        for c in 0..<cols {
            for r in 0..<rows {
                let rect = CGRect(
                    x: x0 + bodyW * CGFloat(c) / CGFloat(cols),
                    y: y0 + bodyH * CGFloat(r) / CGFloat(rows),
                    width: bodyW / CGFloat(cols),
                    height: bodyH / CGFloat(rows)
                )
                let piece = CALayer()
                piece.actions = FX.noActions
                piece.contents = sprite.image
                // 맥의 레이어는 y가 위로 증가하므로 contentsRect도 아래가 0이다.
                piece.contentsRect = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height)
                piece.bounds = CGRect(x: 0, y: 0, width: w * rect.width, height: h * rect.height)
                piece.opacity = 0
                if sprite.pixelated { piece.magnificationFilter = .nearest }
                ctx.container.addSublayer(piece)
                let local = CGPoint(x: (rect.midX - 0.5) * w, y: (rect.midY - 0.5) * h)
                let start = center.offset(local.x, local.y)
                let angle = atan2(local.y, local.x) + FX.rand(-0.4...0.4)
                let v = CGVector.polar(angle, FX.rand(speed))
                FX.fly(piece, FX.Flight(
                    from: start, velocity: CGVector(dx: v.dx, dy: v.dy + 120), gravity: gravity,
                    duration: CFTimeInterval.random(in: duration), delay: ctx.delay,
                    spin: FX.rand(-spin...spin), scales: [1, 0.5], opacities: [1, 1, 0], opacityTimes: [0, 0.5, 1], drag: 2
                ), base: ctx.base)
            }
        }
    }

    func add(_ layer: CALayer, to ctx: FXContext, behind: Bool = false) {
        if behind {
            ctx.container.insertSublayer(layer, at: 0)
        } else {
            ctx.container.addSublayer(layer)
        }
    }
}

// MARK: - 모양 그림

enum Shapes {
    static func star(points: Int, outer: CGFloat, inner: CGFloat, center: CGPoint, rotation: CGFloat = -.pi / 2) -> CGPath {
        let path = CGMutablePath()
        for i in 0..<(points * 2) {
            let r = i % 2 == 0 ? outer : inner
            let a = rotation + CGFloat(i) * .pi / CGFloat(points)
            let p = CGPoint(x: center.x + cos(a) * r, y: center.y + sin(a) * r)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        return path
    }

    static func triangle(size: CGFloat, center: CGPoint) -> CGPath {
        let path = CGMutablePath()
        for i in 0..<3 {
            let a = -.pi / 2 + CGFloat(i) * 2 * .pi / 3
            let p = CGPoint(x: center.x + cos(a) * size / 2, y: center.y - sin(a) * size / 2)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        path.closeSubpath()
        return path
    }

    /// 안쪽으로 오목한 네 갈래 반짝이.
    static func sparkle(center c: CGPoint, radius r: CGFloat, waist: CGFloat = 0.12) -> CGPath {
        let path = CGMutablePath()
        let w = r * waist
        path.move(to: CGPoint(x: c.x, y: c.y + r))
        path.addQuadCurve(to: CGPoint(x: c.x + r, y: c.y), control: CGPoint(x: c.x + w, y: c.y + w))
        path.addQuadCurve(to: CGPoint(x: c.x, y: c.y - r), control: CGPoint(x: c.x + w, y: c.y - w))
        path.addQuadCurve(to: CGPoint(x: c.x - r, y: c.y), control: CGPoint(x: c.x - w, y: c.y - w))
        path.addQuadCurve(to: CGPoint(x: c.x, y: c.y + r), control: CGPoint(x: c.x - w, y: c.y + w))
        path.closeSubpath()
        return path
    }

    /// 경로 안쪽 가장자리에 드리우는 그림자 (유리·금속의 테두리 빛과 그늘).
    static func innerShadow(_ ctx: CGContext, path: CGPath, offset: CGSize, blur: CGFloat, color: CGColor) {
        ctx.saveGState()
        ctx.addPath(path)
        ctx.clip()
        let bb = path.boundingBoxOfPath.insetBy(dx: -blur * 4 - abs(offset.width) * 2, dy: -blur * 4 - abs(offset.height) * 2)
        let ring = CGMutablePath()
        ring.addRect(bb)
        ring.addPath(path)
        ctx.setShadow(offset: offset, blur: blur, color: color)
        ctx.addPath(ring)
        ctx.setFillColor(CGColor(gray: 0, alpha: 1))
        ctx.fillPath(using: .evenOdd)
        ctx.restoreGState()
    }

    /// 가운데가 밝고 가장자리로 갈수록 투명해지는 빛 방울.
    static func glowDot(color: CGColor, radius: CGFloat, core: CGFloat = 0.35) -> Sprite {
        let size = CGSize(width: radius * 2, height: radius * 2)
        let image = GlyphArt.render(size: size) { ctx in
            let colors = [CGColor.white, color.mixed(with: .white, 0.25), color.withAlpha(0.55), color.withAlpha(0)] as CFArray
            let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: [0, core * 0.6, core, 1])!
            ctx.drawRadialGradient(gradient, startCenter: CGPoint(x: radius, y: radius), startRadius: 0,
                                   endCenter: CGPoint(x: radius, y: radius), endRadius: radius, options: [])
        }
        return Sprite(image: image, size: size)
    }
}


/// 글자 색 고르기: 스타일 기본 / 무지개(글자마다 다른 색) / 한 가지 색.
enum GlyphColor: Equatable {
    case style
    case rainbow
    /// 0xRRGGBB. 연한 색 → 진한 색 7단계로 만들어 빨리 칠수록 진해진다.
    case single(Int)

    func palette(base: [CGColor]) -> [CGColor] {
        guard case .single(let hex) = self else { return base }
        let c = NSColor(cgColor: .hex(UInt32(hex)))?.usingColorSpace(.deviceRGB) ?? .systemPink
        var h: CGFloat = 0, s: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        c.getHue(&h, saturation: &s, brightness: &b, alpha: &a)
        let count = max(base.count, 2)
        return (0..<count).map { i in
            let t = CGFloat(i) / CGFloat(count - 1)
            let sat = min(1, max(0.08, s * (0.55 + 0.6 * t)))
            let bri = min(1, max(0.25, b * (1.12 - 0.22 * t)))
            return NSColor(hue: h, saturation: sat, brightness: bri, alpha: 1).cgColor
        }
    }
}
