import AppKit
import QuartzCore

/// 골드: 명조 글자에 금박을 입힌다. 떠 있는 동안 빛이 한 번 스치고,
/// 터질 때는 금가루와 금박 조각으로 부서져 반짝이며 흩날린다.
/// 빨리 칠수록 샴페인 골드 → 짙은 금 → 로즈골드로 바뀐다. 한 가지 색을 고르면 그 색의 금속이 된다.
@MainActor
final class GoldStyle: StyleKit, PopStyle {
    let id = PopStyleID.gold
    let riseHeight: CGFloat = 38
    let tilts = false
    var entrance: GlyphEntrance { .glide }

    private let refSize: CGFloat = 64

    init() {
        super.init(palette: [
            .hex(0xF2D99C), .hex(0xF0CC7C), .hex(0xEBBE5E), .hex(0xE4AE4A),
            .hex(0xDF9F46), .hex(0xE3916A), .hex(0xE8806E),
        ])
    }

    func toneIndex(heat: CGFloat) -> Int { rampTone(heat: heat, spread: 1) }
    func glyphScale(heat: CGFloat) -> CGFloat { (56 + heat * 10) / refSize }

    private func font(_ size: CGFloat) -> CTFont {
        for name in [fontOverride, PopStyleID.gold.defaultFont, "AppleMyungjo"].compactMap({ $0 }) {
            if let f = NSFont(name: name, size: size) { return f as CTFont }
        }
        return NSFont.systemFont(ofSize: size, weight: .bold) as CTFont
    }

    // MARK: 글자 그림

    func glyph(_ text: String, tone: Int) -> Sprite {
        glyphCache.sprite("\(text)|\(tone)") { renderGold(text, color: color(tone), size: refSize) }
    }

    /// 금속 글자의 빛과 그늘. 위는 밝고, 가운데쯤 어두운 띠가 있고, 아래는 반사광으로 다시 밝다.
    private func metal(_ c: CGColor) -> CGGradient {
        let colors = [
            c.mixed(with: .white, 0.25),            // 아래 반사광
            c.mixed(with: .black, 0.42),            // 수평선 아래 그늘
            c.mixed(with: .white, 0.18),            // 수평선 위
            c,
            c.mixed(with: .white, 0.78),            // 맨 위 하이라이트
        ] as CFArray
        return CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: [0, 0.4, 0.46, 0.72, 1])!
    }

    func renderGold(_ text: String, color c: CGColor, size: CGFloat) -> Sprite {
        let path = GlyphArt.safePath(for: text, font: font(size))
        return renderMetal(path: path, color: c, size: size)
    }

    private func renderMetal(path: CGPath, color c: CGColor, size: CGFloat) -> Sprite {
        let bb = path.boundingBoxOfPath
        let pad = size * 0.22 + 4
        let canvas = CGSize(width: bb.width + pad * 2, height: bb.height + pad * 2)
        let image = GlyphArt.render(size: canvas) { ctx in
            ctx.translateBy(x: pad - bb.minX, y: pad - bb.minY)
            ctx.setLineJoin(.round)
            // 바닥에 떨어지는 부드러운 그림자와, 밝은 배경에서도 읽히게 하는 짙은 테두리
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.04), blur: size * 0.14, color: CGColor(gray: 0, alpha: 0.42))
            ctx.addPath(path)
            ctx.setLineWidth(size * 0.04)
            ctx.setStrokeColor(c.mixed(with: .black, 0.68).withAlpha(0.9))
            ctx.setFillColor(c.mixed(with: .black, 0.5))
            ctx.drawPath(using: .fillStroke)
            ctx.restoreGState()
            // 금속 면
            ctx.saveGState()
            ctx.addPath(path)
            ctx.clip()
            ctx.drawLinearGradient(metal(c), start: CGPoint(x: 0, y: bb.minY), end: CGPoint(x: 0, y: bb.maxY), options: [])
            ctx.restoreGState()
            // 위쪽 가장자리의 밝은 빛과 아래쪽 가장자리의 그늘 (도톰한 금박 느낌)
            Shapes.innerShadow(ctx, path: path, offset: CGSize(width: 0, height: -size * 0.025), blur: size * 0.02,
                               color: CGColor(gray: 1, alpha: 0.85))
            Shapes.innerShadow(ctx, path: path, offset: CGSize(width: 0, height: size * 0.03), blur: size * 0.03,
                               color: c.mixed(with: .black, 0.6).withAlpha(0.55))
        }
        // 빛이 스칠 때 글자 밖으로 새지 않게 가릴 글자 모양
        let mask = GlyphArt.render(size: canvas, scale: 1) { ctx in
            ctx.translateBy(x: pad - bb.minX, y: pad - bb.minY)
            ctx.addPath(path)
            ctx.setFillColor(CGColor(gray: 1, alpha: 1))
            ctx.fillPath()
        }
        let center = CGPoint(x: bb.midX, y: bb.midY)
        return Sprite(image: image, size: canvas, body: bb.size,
                      samples: GlyphArt.samples(in: path, count: 36, center: center), mask: mask)
    }

    // MARK: 모양 그림

    private func dust(_ tone: Int, radius: CGFloat = 4) -> Sprite {
        shapeCache.sprite("dust|\(tone)|\(radius)") { Shapes.glowDot(color: color(tone).mixed(with: .white, 0.2), radius: radius, core: 0.45) }
    }

    /// 금박 조각: 작은 마름모. 날아가며 앞뒤로 뒤집혀 빛을 받는다.
    private func flake(_ tone: Int) -> Sprite {
        shapeCache.sprite("flake|\(tone)") {
            let c = color(tone)
            let canvas = CGSize(width: 8, height: 10)
            let image = GlyphArt.render(size: canvas) { ctx in
                let p = CGMutablePath()
                p.move(to: CGPoint(x: 4, y: 9.5))
                p.addLine(to: CGPoint(x: 7.5, y: 5))
                p.addLine(to: CGPoint(x: 4, y: 0.5))
                p.addLine(to: CGPoint(x: 0.5, y: 5))
                p.closeSubpath()
                ctx.addPath(p)
                ctx.clip()
                ctx.drawLinearGradient(metal(c), start: CGPoint(x: 0, y: 0), end: CGPoint(x: 0, y: 10), options: [])
            }
            return Sprite(image: image, size: canvas)
        }
    }

    private func sparkle(_ tone: Int, radius: CGFloat = 14) -> Sprite {
        shapeCache.sprite("sparkle|\(tone)|\(radius)") {
            let c = color(tone)
            let pad = radius * 0.6
            let canvas = CGSize(width: (radius + pad) * 2, height: (radius + pad) * 2)
            let image = GlyphArt.render(size: canvas) { ctx in
                let center = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
                let path = Shapes.sparkle(center: center, radius: radius)
                ctx.setShadow(offset: .zero, blur: radius * 0.6, color: c.withAlpha(0.9))
                ctx.addPath(path)
                ctx.setFillColor(c.mixed(with: .white, 0.7))
                ctx.fillPath()
            }
            return Sprite(image: image, size: canvas)
        }
    }

    /// 가운데가 가장 밝고 양끝으로 사라지는 금빛 실선.
    private func hairline(_ tone: Int, width: CGFloat) -> Sprite {
        shapeCache.sprite("line|\(tone)|\(width)") {
            let c = color(tone)
            let pad: CGFloat = 8
            let canvas = CGSize(width: width + pad * 2, height: 1.6 + pad * 2)
            let image = GlyphArt.render(size: canvas) { ctx in
                let r = CGRect(x: pad, y: pad, width: width, height: 1.6)
                ctx.setShadow(offset: .zero, blur: 5, color: c.withAlpha(0.8))
                ctx.addRect(r)
                ctx.clip()
                let colors = [c.withAlpha(0), c, c.mixed(with: .white, 0.85), c, c.withAlpha(0)] as CFArray
                let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors,
                                          locations: [0, 0.3, 0.5, 0.7, 1])!
                ctx.drawLinearGradient(gradient, start: CGPoint(x: r.minX, y: 0), end: CGPoint(x: r.maxX, y: 0), options: [])
            }
            return Sprite(image: image, size: canvas)
        }
    }

    private func ring(_ tone: Int, width: CGFloat, height: CGFloat) -> Sprite {
        shapeCache.sprite("ring|\(tone)|\(width)|\(height)") {
            let c = color(tone)
            let pad: CGFloat = 8
            let canvas = CGSize(width: width + pad * 2, height: height + pad * 2)
            let image = GlyphArt.render(size: canvas) { ctx in
                ctx.setShadow(offset: .zero, blur: 4, color: c.withAlpha(0.7))
                ctx.addEllipse(in: CGRect(x: pad, y: pad, width: width, height: height))
                ctx.setLineWidth(1.4)
                ctx.setStrokeColor(c.mixed(with: .white, 0.4))
                ctx.strokePath()
            }
            return Sprite(image: image, size: canvas)
        }
    }

    // MARK: 빛 스침

    /// 글자 위로 비스듬한 빛줄기가 한 번 지나간다. glyph 레이어 안에 붙여서 글자와 함께 움직인다.
    private func glint(on glyph: CALayer, mask: CGImage, begin: CFTimeInterval, duration: CFTimeInterval = 0.32) {
        let bounds = glyph.bounds
        let holder = CALayer()
        holder.actions = FX.noActions
        holder.frame = bounds
        let maskLayer = CALayer()
        maskLayer.actions = FX.noActions
        maskLayer.contents = mask
        maskLayer.frame = bounds
        holder.mask = maskLayer
        let band = CAGradientLayer()
        band.actions = FX.noActions
        band.colors = [CGColor(gray: 1, alpha: 0), CGColor(gray: 1, alpha: 0.9), CGColor(gray: 1, alpha: 0)]
        band.startPoint = CGPoint(x: 0, y: 0.5)
        band.endPoint = CGPoint(x: 1, y: 0.5)
        band.bounds = CGRect(x: 0, y: 0, width: max(18, bounds.width * 0.32), height: bounds.height * 1.8)
        band.transform = CATransform3DMakeRotation(-0.38, 0, 0, 1)
        band.position = CGPoint(x: -bounds.width * 0.3, y: bounds.midY)
        band.opacity = 0
        holder.addSublayer(band)
        glyph.addSublayer(holder)
        let move = CABasicAnimation(keyPath: "position.x")
        move.fromValue = -bounds.width * 0.25
        move.toValue = bounds.width * 1.25
        FX.play(band, [move, FX.keyframes("opacity", [1, 1])], base: begin, duration: duration,
                timing: CAMediaTimingFunction(name: .easeInEaseOut))
    }

    // MARK: 터지기

    func burst(glyph: CALayer, sprite: Sprite, tone: Int, at center: CGPoint, scale: CGFloat, ctx: FXContext) {
        // 터지기 직전에 빛이 한 번 스치고, 지나가자마자 금가루로 부서진다.
        if let mask = sprite.mask {
            glint(on: glyph, mask: mask, begin: ctx.base + max(0, ctx.delay - 0.3))
        }
        var ctx = ctx
        ctx.delay = max(ctx.delay, 0.16)
        vanish(glyph, scales: [1, 1.04, 1.07], duration: 0.42, ctx: ctx)

        // 은은한 후광
        let halo = FX.spriteLayer(Shapes.glowDot(color: color(tone), radius: 46, core: 0.2), scale: scale)
        add(halo, to: ctx, behind: true)
        FX.bloom(halo, at: center, base: ctx.base, delay: ctx.delay, duration: 0.5, scales: [0.7, 1.3], opacities: [0.4, 0])

        // 글자 모양 그대로 부서지는 금가루와 금박 조각
        let points = sprite.samples.isEmpty ? [CGPoint.zero] : sprite.samples
        for i in 0..<ctx.count(24) {
            let p = points[i % points.count]
            let from = center.offset(p.x * scale, p.y * scale)
            let away = atan2(p.y, p.x)
            let isFlake = i % 3 != 0
            let t = nearTone(tone)
            let layer = FX.spriteLayer(isFlake ? flake(t) : dust(t), scale: FX.rand(0.6...1.1))
            add(layer, to: ctx)
            FX.fly(layer, FX.Flight(
                from: from, velocity: .polar(away + FX.rand(-0.6...0.6), FX.rand(30...120)).adding(dy: 50),
                gravity: -150, duration: CFTimeInterval.random(in: 0.9...1.35), delay: ctx.delay + Double.random(in: 0...0.08),
                spin: isFlake ? FX.rand(-4...4) : 0, scales: [1, 0.5], opacities: [1, 1, 0], opacityTimes: [0, 0.55, 1],
                drag: 2.6, flipRate: isFlake ? FX.rand(1.5...3.5) : 0
            ), base: ctx.base)
        }

        // 반짝이: 글자 둘레 여기저기서 차례로 반짝인다.
        let w = sprite.body.width * scale, h = sprite.body.height * scale
        for i in 0..<max(2, min(4, ctx.count(3))) {
            let layer = FX.spriteLayer(sparkle(max(0, tone - 1), radius: FX.rand(8...14)))
            add(layer, to: ctx)
            let at = center.offset(FX.rand(-0.65...0.65) * w, FX.rand(-0.6...0.7) * h)
            FX.bloom(layer, at: at, base: ctx.base, delay: ctx.delay + Double(i) * 0.07, duration: 0.5,
                     scales: [0, 1.1, 0], opacities: [1, 1, 0], rotation: (0, 0.8))
        }
    }

    func composeTick(glyph: CALayer, at center: CGPoint, tone: Int, ctx: FXContext) {
        let layer = FX.spriteLayer(sparkle(max(0, tone - 1), radius: 9))
        add(layer, to: ctx)
        FX.bloom(layer, at: center.offset(FX.rand(-26...26), FX.rand(10...28)), base: ctx.base, duration: 0.36,
                 scales: [0, 1, 0], opacities: [1, 1, 0], rotation: (0, 0.6))
    }

    // MARK: 특수 키

    /// 금빛 실선이 가운데서 양옆으로 그어지고, 큰 반짝이와 금가루가 흩날린다.
    func enter(at point: CGPoint, ctx: FXContext) {
        let tone = rampTone(heat: max(ctx.heat, 0.3), spread: 1)
        let y = point.offset(0, 74)
        let width: CGFloat = 230
        let line = FX.spriteLayer(hairline(tone, width: width))
        add(line, to: ctx)
        line.position = y
        FX.play(line, [
            FX.keyframes("transform.scale.x", [0, 1, 1], times: [0, 0.45, 1], timing: FX.easeOutQuint),
            FX.keyframes("opacity", [1, 1, 0], times: [0, 0.6, 1]),
        ], base: ctx.base, duration: 0.95)

        for side in [-1.0, 1.0] as [CGFloat] {
            let spark = FX.spriteLayer(sparkle(max(0, tone - 1), radius: 10))
            add(spark, to: ctx)
            spark.position = y
            FX.play(spark, [
                FX.keyframes("position.x", [y.x, y.x + side * width * 0.5], timing: FX.easeOutQuint),
                FX.keyframes("transform.scale", [0.4, 1, 0.2], times: [0, 0.45, 1]),
                FX.keyframes("transform.rotation.z", [0, side * 1.2]),
                FX.keyframes("opacity", [1, 1, 0], times: [0, 0.55, 1]),
            ], base: ctx.base, duration: 0.8)
        }

        let star = FX.spriteLayer(sparkle(max(0, tone - 1), radius: 26))
        add(star, to: ctx)
        FX.bloom(star, at: y.offset(0, 2), base: ctx.base, delay: 0.05, duration: 0.7,
                 scales: [0, 1.15, 0.9, 0], opacities: [1, 1, 1, 0], rotation: (0, 0.9), timing: CAMediaTimingFunction(name: .easeOut))

        for _ in 0..<ctx.count(18) {
            let t = nearTone(tone)
            let layer = FX.spriteLayer(Bool.random() ? flake(t) : dust(t, radius: 3.5), scale: FX.rand(0.6...1.1))
            add(layer, to: ctx)
            let from = y.offset(FX.rand(-0.45...0.45) * width, 0)
            FX.fly(layer, FX.Flight(
                from: from, velocity: CGVector(dx: FX.rand(-30...30), dy: FX.rand(-10...70)), gravity: -170,
                duration: CFTimeInterval.random(in: 0.9...1.3), delay: Double.random(in: 0.05...0.3),
                spin: FX.rand(-3...3), scales: [1, 0.5], opacities: [1, 1, 0], opacityTimes: [0, 0.6, 1],
                drag: 1.8, flipRate: FX.rand(1.5...3)
            ), base: ctx.base)
        }
    }

    /// 금가루가 커서로 모여들며 작게 반짝인다.
    func backspace(at point: CGPoint, ctx: FXContext) {
        let n = 9
        let spin = FX.randAngle()
        for i in 0..<n {
            let angle = spin + CGFloat(i) * 2 * .pi / CGFloat(n)
            let layer = FX.spriteLayer(dust(2, radius: 3.5))
            add(layer, to: ctx)
            let start = point.offset(cos(angle) * 46, sin(angle) * 46)
            layer.position = start
            FX.play(layer, [
                FX.keyframes("position", [start, point], timing: FX.easeInQuad),
                FX.keyframes("opacity", [0, 1, 0], times: [0, 0.4, 1]),
            ], base: ctx.base, duration: 0.26)
        }
        let star = FX.spriteLayer(sparkle(1, radius: 10))
        add(star, to: ctx)
        FX.bloom(star, at: point, base: ctx.base, delay: 0.22, duration: 0.3, scales: [0, 1, 0], opacities: [1, 1, 0], rotation: (0, 0.7))
    }

    func space(at point: CGPoint, ctx: FXContext) {
        let layer = FX.spriteLayer(ring(1, width: 120, height: 26))
        add(layer, to: ctx)
        FX.bloom(layer, at: point, base: ctx.base, duration: 0.55, scales: [0.2, 1.0], opacities: [0.8, 0], timing: FX.easeOutQuint)
    }

    func milestone(_ combo: Int, at point: CGPoint, ctx: FXContext) {
        let tone = 3
        let text = String(localized: "\(combo) COMBO")
        let size = refSize * 0.62
        let sprite = renderGold(text, color: color(tone), size: size)
        let layer = FX.spriteLayer(sprite)
        add(layer, to: ctx)
        layer.position = point
        FX.play(layer, [
            FX.keyframes("opacity", [0, 1, 1, 0], times: [0, 0.15, 0.82, 1]),
            FX.keyframes("transform.scale", [0.9, 1, 1, 1.03], times: [0, 0.2, 0.82, 1], timing: CAMediaTimingFunction(name: .easeOut)),
            FX.keyframes("position.y", [point.y - 8, point.y, point.y + 14], times: [0, 0.2, 1]),
        ], base: ctx.base, duration: 1.3)
        if let mask = sprite.mask { glint(on: layer, mask: mask, begin: ctx.base + 0.25, duration: 0.4) }

        let line = FX.spriteLayer(hairline(tone, width: sprite.body.width + 60))
        add(line, to: ctx)
        line.position = point.offset(0, -sprite.body.height * 0.75)
        FX.play(line, [
            FX.keyframes("transform.scale.x", [0, 1, 1], times: [0, 0.35, 1], timing: FX.easeOutQuint),
            FX.keyframes("opacity", [1, 1, 0], times: [0, 0.75, 1]),
        ], base: ctx.base, delay: 0.1, duration: 1.1)
        for i in 0..<3 {
            let star = FX.spriteLayer(sparkle(1, radius: FX.rand(9...14)))
            add(star, to: ctx)
            let at = point.offset(FX.rand(-0.6...0.6) * sprite.body.width, FX.rand(-0.2...0.9) * sprite.body.height)
            FX.bloom(star, at: at, base: ctx.base, delay: 0.2 + Double(i) * 0.12, duration: 0.5,
                     scales: [0, 1, 0], opacities: [1, 1, 0], rotation: (0, 0.8))
        }
    }

    func embers(from: CGPoint, to: CGPoint, ctx: FXContext) {
        for i in 0..<3 {
            let layer = FX.spriteLayer(dust(3 + i % 2, radius: 3.5))
            add(layer, to: ctx)
            let t = CGFloat(i) / 3
            let p = CGPoint(x: from.x + (to.x - from.x) * t + FX.rand(-10...10), y: from.y + (to.y - from.y) * t)
            FX.fly(layer, FX.Flight(
                from: p, velocity: CGVector(dx: FX.rand(-25...25), dy: FX.rand(40...80)), gravity: 0,
                duration: 0.6, delay: Double(i) * 0.05, scales: [1, 0.3], opacities: [1, 1, 0]
            ), base: ctx.base)
        }
    }
}
