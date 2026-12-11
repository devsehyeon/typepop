import AppKit
import QuartzCore

/// 네온: 빛나는 간판 글자. 하얗게 번쩍인 뒤 유리 조각과 불꽃 줄기로 흩어진다.
/// 어두운 화면에서 가장 예쁘고, 밝은 화면에서는 색 테두리와 빛 번짐으로 보인다.
@MainActor
final class NeonStyle: StyleKit, PopStyle {
    let id = PopStyleID.neon
    let riseHeight: CGFloat = 40
    let tilts = true

    private let fontName = "BMDoHyeon-OTF"
    private let refSize: CGFloat = 64

    init() {
        super.init(palette: [
            .hex(0x00E5FF), .hex(0x3D8BFF), .hex(0x9D5CFF),
            .hex(0xFF2BD6), .hex(0xFF2E6E), .hex(0xFF8A00), .hex(0xFFD60A),
        ])
    }

    func toneIndex(heat: CGFloat) -> Int { rampTone(heat: heat) }
    func glyphScale(heat: CGFloat) -> CGFloat { (54 + heat * 16) / refSize }

    // MARK: 글자 그림

    func glyph(_ text: String, tone: Int) -> Sprite {
        glyphCache.sprite("\(text)|\(tone)") { renderNeon(text, color: color(tone), size: refSize) }
    }

    func renderNeon(_ text: String, color: CGColor, size: CGFloat) -> Sprite {
        let font = GlyphArt.font(named: fontOverride ?? fontName, size: size)
        let path = GlyphArt.safePath(for: text, font: font)
        let bb = path.boundingBoxOfPath
        let glow: CGFloat = size * 0.32
        let pad = glow + 4
        let canvas = CGSize(width: bb.width + pad * 2, height: bb.height + pad * 2)
        let image = GlyphArt.render(size: canvas) { ctx in
            ctx.translateBy(x: pad - bb.minX, y: pad - bb.minY)
            ctx.setLineJoin(.round)
            // 바깥 빛 번짐 (넓게, 좁게)
            for (blur, alpha) in [(glow, 0.95), (glow * 0.45, 0.9)] as [(CGFloat, CGFloat)] {
                ctx.saveGState()
                ctx.setShadow(offset: .zero, blur: blur, color: color.withAlpha(alpha))
                ctx.addPath(path)
                ctx.setLineWidth(size * 0.05)
                ctx.setStrokeColor(color)
                ctx.setFillColor(color.withAlpha(0.85))
                ctx.drawPath(using: .fillStroke)
                ctx.restoreGState()
            }
            // 뜨거운 속심
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: size * 0.06, color: color.mixed(with: .white, 0.4))
            ctx.addPath(path)
            ctx.setFillColor(color.mixed(with: .white, 0.62))
            ctx.fillPath()
            ctx.restoreGState()
            // 관 테두리
            ctx.addPath(path)
            ctx.setLineWidth(size * 0.028)
            ctx.setStrokeColor(color.mixed(with: .black, 0.05))
            ctx.strokePath()
        }
        return Sprite(image: image, size: canvas, body: bb.size)
    }

    // MARK: 모양 그림

    private func dot(_ tone: Int, radius: CGFloat = 9, core: CGFloat = 0.35) -> Sprite {
        shapeCache.sprite("dot|\(tone)|\(radius)|\(core)") { Shapes.glowDot(color: color(tone), radius: radius, core: core) }
    }

    /// 머리가 하얗고 꼬리로 갈수록 색이 빠지는 불꽃 줄기. 오른쪽(+x)이 머리.
    private func streak(_ tone: Int) -> Sprite {
        shapeCache.sprite("streak|\(tone)") {
            let c = color(tone)
            let canvas = CGSize(width: 40, height: 12)
            let image = GlyphArt.render(size: canvas) { ctx in
                let r = CGRect(x: 4, y: 4, width: 32, height: 4)
                ctx.setShadow(offset: .zero, blur: 5, color: c)
                ctx.addPath(CGPath(roundedRect: r, cornerWidth: 2, cornerHeight: 2, transform: nil))
                ctx.clip()
                let colors = [c.withAlpha(0), c, CGColor.white] as CFArray
                let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: [0, 0.6, 1])!
                ctx.drawLinearGradient(gradient, start: CGPoint(x: r.minX, y: 0), end: CGPoint(x: r.maxX, y: 0), options: [])
            }
            return Sprite(image: image, size: canvas)
        }
    }

    private func ring(_ tone: Int, width: CGFloat = 150, height: CGFloat = 150, line: CGFloat = 4) -> Sprite {
        shapeCache.sprite("ring|\(tone)|\(width)|\(height)|\(line)") {
            let c = color(tone)
            let pad: CGFloat = 14
            let canvas = CGSize(width: width + pad * 2, height: height + pad * 2)
            let image = GlyphArt.render(size: canvas) { ctx in
                let r = CGRect(x: pad, y: pad, width: width, height: height)
                ctx.setShadow(offset: .zero, blur: 10, color: c)
                ctx.addEllipse(in: r)
                ctx.setLineWidth(line)
                ctx.setStrokeColor(c.mixed(with: .white, 0.35))
                ctx.strokePath()
            }
            return Sprite(image: image, size: canvas)
        }
    }

    // MARK: 터지기

    func burst(glyph: CALayer, sprite: Sprite, tone: Int, at center: CGPoint, scale: CGFloat, ctx: FXContext) {
        // 글자가 하얗게 번쩍이며 부푼다.
        vanish(glyph, scales: [1, 1.1, 1.55], duration: 0.14, ctx: ctx)
        let flash = FX.spriteLayer(dot(tone, radius: 30, core: 0.5), scale: scale / 0.75)
        add(flash, to: ctx)
        FX.bloom(flash, at: center, base: ctx.base, delay: ctx.delay, duration: 0.13, scales: [0.4, 1.1], opacities: [0.85, 0])

        // 유리 조각
        shatter(sprite, at: center, scale: scale, grid: (3, 3), ctx: ctx,
                speed: 120...300, gravity: -900, duration: 0.38...0.55, spin: 9)

        // 충격파 고리
        let ringLayer = FX.spriteLayer(ring(tone), scale: 0.75 + ctx.heat * 0.45)
        add(ringLayer, to: ctx)
        FX.bloom(ringLayer, at: center, base: ctx.base, delay: ctx.delay, duration: 0.38,
                 scales: [0.12, 1.0], opacities: [1, 0], timing: FX.easeOutQuint)

        // 불꽃 줄기
        for _ in 0..<ctx.count(13) {
            let t = (tone + Int.random(in: -1...1) + palette.count) % palette.count
            let layer = FX.spriteLayer(streak(t), scale: FX.rand(0.7...1.2))
            add(layer, to: ctx)
            let angle = FX.randAngle()
            FX.fly(layer, FX.Flight(
                from: center, velocity: .polar(angle, FX.rand(360...780) * (1 + ctx.heat * 0.3)),
                gravity: -320, duration: CFTimeInterval.random(in: 0.3...0.5), delay: ctx.delay,
                scales: [1, 0.25], opacities: [1, 1, 0], opacityTimes: [0, 0.45, 1], drag: 3, orientToVelocity: true
            ), base: ctx.base)
        }
        // 떨어지는 불티
        for _ in 0..<ctx.count(7) {
            let layer = FX.spriteLayer(dot(tone, radius: 7), scale: FX.rand(0.6...1.1))
            add(layer, to: ctx)
            FX.fly(layer, FX.Flight(
                from: center, velocity: .polar(FX.randAngle(), FX.rand(100...300)).adding(dy: 120),
                gravity: -800, duration: CFTimeInterval.random(in: 0.6...0.95), delay: ctx.delay,
                scales: [1, 0.3], opacities: [1, 0.9, 0], drag: 2
            ), base: ctx.base)
        }
    }

    func composeTick(glyph: CALayer, at center: CGPoint, tone: Int, ctx: FXContext) {
        let ringLayer = FX.spriteLayer(ring(tone, width: 90, height: 90, line: 3))
        add(ringLayer, to: ctx)
        FX.bloom(ringLayer, at: center, base: ctx.base, duration: 0.22, scales: [0.3, 0.9], opacities: [0.9, 0])
        for _ in 0..<3 {
            let layer = FX.spriteLayer(streak(tone), scale: 0.6)
            add(layer, to: ctx)
            FX.fly(layer, FX.Flight(
                from: center, velocity: .polar(FX.randAngle(), 420), gravity: 0, duration: 0.18,
                scales: [1, 0.3], opacities: [1, 0], opacityTimes: [0, 1], drag: 3, orientToVelocity: true
            ), base: ctx.base)
        }
    }

    // MARK: 특수 키

    func enter(at point: CGPoint, ctx: FXContext) {
        // 불꽃놀이: 빛줄기가 솟아올라 터지고, 꼭대기에서 "팡!" 간판이 깜빡인다.
        let tone = rampTone(heat: max(ctx.heat, 0.4))
        let apex = point.offset(FX.rand(-10...10), 96)
        let rise: CFTimeInterval = 0.26
        let rocket = FX.spriteLayer(streak(tone), scale: 1.4)
        add(rocket, to: ctx)
        rocket.position = point
        let path = CGMutablePath()
        path.move(to: point)
        path.addLine(to: apex)
        let move = CAKeyframeAnimation(keyPath: "position")
        move.path = path
        move.rotationMode = .rotateAuto
        move.timingFunction = FX.easeOutQuint
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        fade.values = [1, 1, 0]
        fade.keyTimes = [0, 0.9, 1]
        let group = CAAnimationGroup()
        group.animations = [move, fade]
        group.duration = rise
        group.beginTime = ctx.base
        group.fillMode = .forwards
        group.isRemovedOnCompletion = false
        rocket.add(group, forKey: "rocket")

        var late = ctx
        late.delay = rise
        let words = ctx.heat > 0.7 ? AppLanguage.bigWords : AppLanguage.smallWords
        let sign = FX.spriteLayer(renderNeon(words.randomElement()!, color: color(tone), size: refSize), scale: 0.95 + ctx.heat * 0.25)
        add(sign, to: ctx)
        sign.position = apex
        let flicker = FX.steps("opacity", [1, 0.25, 1, 0.5, 1, 0], times: [0, 0.08, 0.16, 0.24, 0.32, 0.97])
        let grow = CAKeyframeAnimation(keyPath: "transform.scale")
        grow.values = [0.4, 1.15, 1.0, 1.04, 1.35]
        grow.keyTimes = [0, 0.15, 0.3, 0.8, 1]
        let signGroup = CAAnimationGroup()
        signGroup.animations = [flicker, grow]
        signGroup.duration = 0.75
        signGroup.beginTime = ctx.base + rise
        signGroup.fillMode = .forwards
        signGroup.isRemovedOnCompletion = false
        sign.add(signGroup, forKey: "sign")

        for (i, s) in [1.3, 0.85].enumerated() {
            let ringLayer = FX.spriteLayer(ring((tone + i * 2) % palette.count, line: 5), scale: s)
            add(ringLayer, to: ctx)
            FX.bloom(ringLayer, at: apex, base: ctx.base, delay: rise + Double(i) * 0.05, duration: 0.55,
                     scales: [0.1, 1.0], opacities: [1, 0], timing: FX.easeOutQuint)
        }
        for i in 0..<ctx.count(34) {
            let t = (tone + i % 3) % palette.count
            let layer = FX.spriteLayer(streak(t), scale: FX.rand(0.9...1.4))
            add(layer, to: ctx)
            let angle = CGFloat(i) * 2 * .pi / CGFloat(ctx.count(34)) + FX.rand(-0.08...0.08)
            FX.fly(layer, FX.Flight(
                from: apex, velocity: .polar(angle, FX.rand(520...900)), gravity: -380,
                duration: CFTimeInterval.random(in: 0.5...0.7), delay: rise,
                scales: [1, 0.2], opacities: [1, 1, 0], opacityTimes: [0, 0.5, 1], drag: 3.5, orientToVelocity: true
            ), base: ctx.base)
        }
        for _ in 0..<ctx.count(14) {
            let layer = FX.spriteLayer(dot(randomTone(), radius: 8), scale: FX.rand(0.6...1.1))
            add(layer, to: ctx)
            FX.fly(layer, FX.Flight(
                from: apex, velocity: .polar(FX.randAngle(), FX.rand(120...360)), gravity: -600,
                duration: CFTimeInterval.random(in: 0.9...1.3), delay: rise,
                scales: [1, 0.3], opacities: [1, 1, 0], drag: 2.5, blinkOut: true
            ), base: ctx.base)
        }
    }

    func backspace(at point: CGPoint, ctx: FXContext) {
        let tone = 2
        let n = 10
        let spin = FX.randAngle()
        for i in 0..<n {
            let angle = spin + CGFloat(i) * 2 * .pi / CGFloat(n)
            let layer = FX.spriteLayer(streak(tone), scale: 0.8)
            add(layer, to: ctx)
            let start = point.offset(cos(angle) * 56, sin(angle) * 56)
            let path = CGMutablePath()
            path.move(to: start)
            path.addLine(to: point)
            let move = CAKeyframeAnimation(keyPath: "position")
            move.path = path
            move.rotationMode = .rotateAuto
            move.timingFunction = FX.easeInQuad
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0, 1, 0]
            fade.keyTimes = [0, 0.4, 1]
            let shrink = CABasicAnimation(keyPath: "transform.scale.x")
            shrink.fromValue = 1.2
            shrink.toValue = 0.2
            let group = CAAnimationGroup()
            group.animations = [move, fade, shrink]
            group.duration = 0.22
            group.beginTime = ctx.base
            group.fillMode = .forwards
            group.isRemovedOnCompletion = false
            layer.position = start
            layer.add(group, forKey: "suck")
        }
        let ringLayer = FX.spriteLayer(ring(tone, width: 110, height: 110, line: 3))
        add(ringLayer, to: ctx)
        FX.bloom(ringLayer, at: point, base: ctx.base, duration: 0.24, scales: [1.0, 0.05], opacities: [0, 1, 0], timing: FX.easeInQuad)
        let core = FX.spriteLayer(dot(tone, radius: 14))
        add(core, to: ctx)
        FX.bloom(core, at: point, base: ctx.base, delay: 0.18, duration: 0.16, scales: [0.4, 1.4], opacities: [1, 0])
    }

    func space(at point: CGPoint, ctx: FXContext) {
        for i in 0..<2 {
            let ringLayer = FX.spriteLayer(ring(i, width: 130, height: 34, line: 3))
            add(ringLayer, to: ctx)
            FX.bloom(ringLayer, at: point, base: ctx.base, delay: Double(i) * 0.07, duration: 0.42,
                     scales: [0.15, 1.0 + CGFloat(i) * 0.2], opacities: [1, 0], timing: FX.easeOutQuint)
        }
    }

    func milestone(_ combo: Int, at point: CGPoint, ctx: FXContext) {
        let tone = palette.count - 3
        let sprite = renderNeon(String(localized: "\(combo) COMBO!"), color: color(tone), size: refSize * 0.7)
        let layer = FX.spriteLayer(sprite)
        add(layer, to: ctx)
        layer.position = point
        let flicker = FX.steps("opacity", [1, 0.2, 1, 0.4, 1, 0], times: [0, 0.06, 0.12, 0.18, 0.24, 0.97])
        let grow = CAKeyframeAnimation(keyPath: "transform.scale")
        grow.values = [0.5, 1.12, 1.0, 1.0, 1.2]
        grow.keyTimes = [0, 0.1, 0.2, 0.85, 1]
        let rise = CABasicAnimation(keyPath: "position.y")
        rise.byValue = 18
        rise.isAdditive = true
        let group = CAAnimationGroup()
        group.animations = [flicker, grow, rise]
        group.duration = 1.1
        group.beginTime = ctx.base
        group.fillMode = .forwards
        group.isRemovedOnCompletion = false
        layer.add(group, forKey: "badge")
        let ringLayer = FX.spriteLayer(ring(tone, width: 220, height: 80, line: 4))
        add(ringLayer, to: ctx)
        FX.bloom(ringLayer, at: point, base: ctx.base, duration: 0.5, scales: [0.2, 1.1], opacities: [1, 0], timing: FX.easeOutQuint)
    }

    func embers(from: CGPoint, to: CGPoint, ctx: FXContext) {
        for i in 0..<4 {
            let layer = FX.spriteLayer(dot(5 + i % 2, radius: 7), scale: FX.rand(0.5...0.9))
            add(layer, to: ctx)
            let t = CGFloat(i) / 4
            let p = CGPoint(x: from.x + (to.x - from.x) * t + FX.rand(-10...10), y: from.y + (to.y - from.y) * t)
            FX.fly(layer, FX.Flight(
                from: p, velocity: CGVector(dx: FX.rand(-40...40), dy: FX.rand(60...120)), gravity: 0,
                duration: 0.55, delay: Double(i) * 0.04, scales: [1, 0.2], opacities: [1, 1, 0], blinkOut: true
            ), base: ctx.base)
        }
    }
}

extension CGVector {
    func adding(dx: CGFloat = 0, dy: CGFloat = 0) -> CGVector { CGVector(dx: self.dx + dx, dy: self.dy + dy) }
}
