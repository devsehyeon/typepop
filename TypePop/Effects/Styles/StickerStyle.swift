import AppKit
import QuartzCore

/// 스티커: 두꺼운 흰 테두리와 진한 그림자를 두른 통통한 글자. 만화 같은 별과 색종이로 팡 터진다.
/// 밝은 문서 위에서도 어두운 편집기 위에서도 잘 보인다.
@MainActor
final class StickerStyle: StyleKit, PopStyle {
    let id = PopStyleID.sticker
    let riseHeight: CGFloat = 40
    let tilts = true

    private let ink = CGColor.hex(0x1D2140)
    private let fontName = "BMJUAOTF"
    private let refSize: CGFloat = 64

    init() {
        super.init(palette: [
            .hex(0x4D8DFF), .hex(0x22C3A6), .hex(0x8BD346),
            .hex(0xFFC93C), .hex(0xFF8A3D), .hex(0xFF4F6D), .hex(0xE8489A),
        ])
    }

    func toneIndex(heat: CGFloat) -> Int { rampTone(heat: heat) }
    func glyphScale(heat: CGFloat) -> CGFloat { (52 + heat * 16) / refSize }

    // MARK: 글자 그림

    func glyph(_ text: String, tone: Int) -> Sprite {
        glyphCache.sprite("\(text)|\(tone)") { renderSticker(text, color: color(tone), size: refSize) }
    }

    func renderSticker(_ text: String, color: CGColor, size: CGFloat) -> Sprite {
        let font = GlyphArt.font(named: fontOverride ?? fontName, size: size)
        let path = GlyphArt.safePath(for: text, font: font)
        let bb = path.boundingBoxOfPath
        let outline = size * 0.2
        let drop = size * 0.075
        let pad = outline / 2 + drop + 3
        let canvas = CGSize(width: bb.width + pad * 2, height: bb.height + pad * 2)
        let image = GlyphArt.render(size: canvas) { ctx in
            ctx.translateBy(x: pad - bb.minX, y: pad - bb.minY + drop / 2)
            ctx.setLineJoin(.round)
            ctx.setLineCap(.round)
            // 바닥에 붙은 진한 그림자
            ctx.saveGState()
            ctx.translateBy(x: 0, y: -drop)
            ctx.addPath(path)
            ctx.setLineWidth(outline)
            ctx.setStrokeColor(ink.withAlpha(0.4))
            ctx.setFillColor(ink.withAlpha(0.4))
            ctx.drawPath(using: .fillStroke)
            ctx.restoreGState()
            // 흰 테두리
            ctx.addPath(path)
            ctx.setLineWidth(outline)
            ctx.setStrokeColor(.white)
            ctx.setFillColor(.white)
            ctx.drawPath(using: .fillStroke)
            // 글자 몸통: 위가 밝고 아래가 짙은 그라데이션
            ctx.saveGState()
            ctx.addPath(path)
            ctx.clip()
            let colors = [color.mixed(with: .white, 0.22), color, color.mixed(with: .black, 0.14)] as CFArray
            let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: [0, 0.45, 1])!
            ctx.drawLinearGradient(gradient, start: CGPoint(x: 0, y: bb.maxY), end: CGPoint(x: 0, y: bb.minY), options: [])
            // 윗부분 반짝임
            ctx.setFillColor(CGColor.white.withAlpha(0.2))
            ctx.fill(CGRect(x: bb.minX - 2, y: bb.minY + bb.height * 0.62, width: bb.width + 4, height: bb.height * 0.5))
            ctx.restoreGState()
            // 몸통 가장자리를 살짝 짙게
            ctx.addPath(path)
            ctx.setLineWidth(size * 0.025)
            ctx.setStrokeColor(color.mixed(with: .black, 0.25).withAlpha(0.6))
            ctx.strokePath()
        }
        return Sprite(image: image, size: canvas, body: bb.size)
    }

    // MARK: 모양 그림

    private enum Bit: CaseIterable { case rect, circle, triangle, star, squiggle }

    private func confetti(_ bit: Bit, tone: Int) -> Sprite {
        shapeCache.sprite("confetti|\(bit)|\(tone)") {
            let c = color(tone)
            let size: CGSize
            switch bit {
            case .rect: size = CGSize(width: 9, height: 14)
            case .circle: size = CGSize(width: 11, height: 11)
            case .triangle: size = CGSize(width: 13, height: 13)
            case .star: size = CGSize(width: 15, height: 15)
            case .squiggle: size = CGSize(width: 18, height: 10)
            }
            let pad: CGFloat = 2.5
            let canvas = CGSize(width: size.width + pad * 2, height: size.height + pad * 2)
            let image = GlyphArt.render(size: canvas) { ctx in
                let r = CGRect(origin: CGPoint(x: pad, y: pad), size: size)
                let path: CGPath
                switch bit {
                case .rect: path = CGPath(roundedRect: r, cornerWidth: 2, cornerHeight: 2, transform: nil)
                case .circle: path = CGPath(ellipseIn: r, transform: nil)
                case .triangle: path = Shapes.triangle(size: size.width, center: CGPoint(x: r.midX, y: r.midY))
                case .star: path = Shapes.star(points: 5, outer: size.width / 2, inner: size.width / 4.4, center: CGPoint(x: r.midX, y: r.midY))
                case .squiggle:
                    let p = CGMutablePath()
                    p.move(to: CGPoint(x: r.minX + 2, y: r.midY))
                    p.addCurve(to: CGPoint(x: r.maxX - 2, y: r.midY),
                               control1: CGPoint(x: r.minX + size.width * 0.35, y: r.maxY + 2),
                               control2: CGPoint(x: r.minX + size.width * 0.65, y: r.minY - 2))
                    ctx.addPath(p)
                    ctx.setLineCap(.round)
                    ctx.setLineWidth(6)
                    ctx.setStrokeColor(ink.withAlpha(0.35))
                    ctx.strokePath()
                    ctx.addPath(p)
                    ctx.setLineWidth(3.6)
                    ctx.setStrokeColor(c)
                    ctx.strokePath()
                    return
                }
                ctx.addPath(path)
                ctx.setFillColor(c)
                ctx.setStrokeColor(ink.withAlpha(0.35))
                ctx.setLineWidth(1.4)
                ctx.setLineJoin(.round)
                ctx.drawPath(using: .fillStroke)
                ctx.saveGState()
                ctx.addPath(path)
                ctx.clip()
                ctx.setFillColor(CGColor.white.withAlpha(0.28))
                ctx.fill(CGRect(x: r.minX, y: r.midY, width: r.width, height: r.height / 2))
                ctx.restoreGState()
            }
            return Sprite(image: image, size: canvas)
        }
    }

    /// 만화의 "팡" 별: 뾰족한 별에 흰 테두리와 그림자.
    private func powStar(tone: Int, radius: CGFloat = 46) -> Sprite {
        let fill: CGColor = (3...4).contains(tone) ? .hex(0xFF7AA8) : .hex(0xFFE14D)
        return shapeCache.sprite("pow|\((3...4).contains(tone))|\(radius)") {
            let pad: CGFloat = 8
            let canvas = CGSize(width: radius * 2 + pad * 2, height: radius * 2 + pad * 2)
            let image = GlyphArt.render(size: canvas) { ctx in
                let c = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
                let path = Shapes.star(points: 11, outer: radius, inner: radius * 0.66, center: c, rotation: 0.2)
                ctx.setLineJoin(.round)
                ctx.saveGState()
                ctx.translateBy(x: 0, y: -4)
                ctx.addPath(path)
                ctx.setFillColor(ink.withAlpha(0.3))
                ctx.fillPath()
                ctx.restoreGState()
                ctx.addPath(path)
                ctx.setLineWidth(7)
                ctx.setStrokeColor(.white)
                ctx.setFillColor(fill)
                ctx.drawPath(using: .fillStroke)
            }
            return Sprite(image: image, size: canvas)
        }
    }

    /// 만화의 집중선 한 가닥.
    private func speedLine() -> Sprite {
        shapeCache.sprite("speedline") {
            let canvas = CGSize(width: 32, height: 11)
            let image = GlyphArt.render(size: canvas) { ctx in
                let r = CGRect(x: 2, y: 2.5, width: 28, height: 6)
                ctx.addPath(CGPath(roundedRect: r, cornerWidth: 3, cornerHeight: 3, transform: nil))
                ctx.setFillColor(.white)
                ctx.setStrokeColor(ink.withAlpha(0.7))
                ctx.setLineWidth(1.8)
                ctx.drawPath(using: .fillStroke)
            }
            return Sprite(image: image, size: canvas)
        }
    }

    /// 스티커 고리: 진한 그림자 위에 흰 띠, 그 가운데 색 띠.
    private func ringSprite(width: CGFloat, height: CGFloat, tone: Int) -> Sprite {
        shapeCache.sprite("ring|\(width)|\(height)|\(tone)") {
            let pad: CGFloat = 8
            let canvas = CGSize(width: width + pad * 2, height: height + pad * 2)
            let image = GlyphArt.render(size: canvas) { ctx in
                let r = CGRect(x: pad, y: pad, width: width, height: height)
                ctx.saveGState()
                ctx.translateBy(x: 0, y: -2)
                ctx.addEllipse(in: r)
                ctx.setLineWidth(9)
                ctx.setStrokeColor(ink.withAlpha(0.35))
                ctx.strokePath()
                ctx.restoreGState()
                ctx.addEllipse(in: r)
                ctx.setLineWidth(8)
                ctx.setStrokeColor(.white)
                ctx.strokePath()
                ctx.addEllipse(in: r)
                ctx.setLineWidth(3.6)
                ctx.setStrokeColor(color(tone))
                ctx.strokePath()
            }
            return Sprite(image: image, size: canvas)
        }
    }

    private func sparkle(tone: Int) -> Sprite {
        shapeCache.sprite("sparkle|\(tone)") {
            let canvas = CGSize(width: 18, height: 18)
            let image = GlyphArt.render(size: canvas) { ctx in
                let path = Shapes.star(points: 4, outer: 8, inner: 2.4, center: CGPoint(x: 9, y: 9))
                ctx.addPath(path)
                ctx.setLineJoin(.round)
                ctx.setLineWidth(1.4)
                ctx.setStrokeColor(ink.withAlpha(0.4))
                ctx.setFillColor(color(tone).mixed(with: .white, 0.55))
                ctx.drawPath(using: .fillStroke)
            }
            return Sprite(image: image, size: canvas)
        }
    }

    // MARK: 터지기

    func burst(glyph: CALayer, sprite: Sprite, tone: Int, at center: CGPoint, scale: CGFloat, ctx: FXContext) {
        // 글자: 살짝 눌렸다가 부풀며 사라진다.
        vanish(glyph, scales: [1, 1.28, 1.7], duration: 0.18, ctx: ctx)

        // 뒤에서 번쩍 펼쳐지는 별
        let star = FX.spriteLayer(powStar(tone: tone), scale: scale * (1.45 + ctx.heat * 0.35))
        add(star, to: ctx, behind: true)
        FX.bloom(star, at: center, base: ctx.base, delay: ctx.delay, duration: 0.26,
                 scales: [0.3, 1.0, 1.1], opacities: [1, 1, 0], rotation: (0, FX.rand(0.25...0.55)), timing: FX.easeOutQuint)

        // 집중선
        let lines = 9
        let spin = FX.randAngle()
        for i in 0..<lines {
            let angle = spin + CGFloat(i) * 2 * .pi / CGFloat(lines)
            let line = FX.spriteLayer(speedLine(), scale: 1.25 + ctx.heat * 0.35)
            add(line, to: ctx)
            let start = center.offset(cos(angle) * 44 * scale, sin(angle) * 44 * scale)
            FX.fly(line, FX.Flight(
                from: start, velocity: .polar(angle, 300), gravity: 0, duration: 0.22, delay: ctx.delay,
                scales: [1, 0.4], opacities: [1, 1, 0], opacityTimes: [0, 0.5, 1], orientToVelocity: true
            ), base: ctx.base)
        }

        // 색종이
        confettiBurst(at: center, count: ctx.count(12), tone: tone, speed: 230...540, ctx: ctx)
    }

    private func confettiBurst(at center: CGPoint, count: Int, tone: Int, speed: ClosedRange<CGFloat>,
                               upward: CGFloat = 140, spreadAngle: ClosedRange<CGFloat>? = nil, ctx: FXContext) {
        for _ in 0..<count {
            let bit = Bit.allCases.randomElement()!
            // 절반은 글자 색 둘레에서, 절반은 아무 색이나.
            let t = Bool.random() ? (tone + Int.random(in: -1...1) + palette.count) % palette.count : randomTone()
            let layer = FX.spriteLayer(confetti(bit, tone: t), scale: FX.rand(1.05...1.6) * (1 + ctx.heat * 0.2))
            add(layer, to: ctx)
            let angle = spreadAngle.map { FX.rand($0) } ?? FX.randAngle()
            let v = CGVector.polar(angle, FX.rand(speed) * (0.9 + ctx.heat * 0.35))
            FX.fly(layer, FX.Flight(
                from: center.offset(FX.rand(-8...8), FX.rand(-8...8)),
                velocity: CGVector(dx: v.dx, dy: v.dy + upward),
                gravity: -1250, duration: CFTimeInterval.random(in: 0.8...1.15), delay: ctx.delay,
                spin: FX.rand(-13...13), startRotation: FX.randAngle(),
                scales: [1, 0.85], opacities: [1, 1, 0], opacityTimes: [0, 0.72, 1],
                drag: 2.6, flipRate: bit == .rect || bit == .squiggle ? FX.rand(1.5...3.5) : 0
            ), base: ctx.base)
        }
    }

    func composeTick(glyph: CALayer, at center: CGPoint, tone: Int, ctx: FXContext) {
        for _ in 0..<3 {
            let layer = FX.spriteLayer(sparkle(tone: tone), scale: FX.rand(0.7...1.1))
            add(layer, to: ctx)
            let angle = FX.randAngle()
            FX.fly(layer, FX.Flight(
                from: center.offset(cos(angle) * 22, sin(angle) * 22), velocity: .polar(angle, 110),
                gravity: 0, duration: 0.3, spin: 4, scales: [0.4, 1.1, 0.2], opacities: [1, 1, 0], drag: 2
            ), base: ctx.base)
        }
    }

    // MARK: 특수 키

    func enter(at point: CGPoint, ctx: FXContext) {
        let words = ctx.heat > 0.7 ? AppLanguage.bigWords : AppLanguage.smallWords
        let tone = rampTone(heat: max(ctx.heat, 0.5))
        let sprite = renderSticker(words.randomElement()!, color: color(tone), size: refSize)
        let scale = (0.95 + ctx.heat * 0.25) * (0.75 + 0.25 * ctx.intensity)
        let hold: CFTimeInterval = 0.5
        let (node, top) = popWord(sprite, at: point, rise: 58, scale: scale, hold: hold, tilt: FX.rand(-0.15...0.15), ctx: ctx)
        var late = ctx
        late.delay = hold
        vanish(node.glyph, scales: [1, 1.15, 1.6], duration: 0.2, ctx: late)
        let star = FX.spriteLayer(powStar(tone: (tone + 3) % palette.count, radius: 60), scale: scale * 1.5)
        add(star, to: ctx, behind: true)
        FX.bloom(star, at: top, base: ctx.base, delay: 0.06, duration: hold + 0.12,
                 scales: [0.2, 1.0, 1.05, 1.25], opacities: [1, 1, 1, 0], rotation: (0, 0.6), timing: FX.easeOutQuint)
        // 처음 튀어 오를 때 한 번, 터질 때 크게 한 번
        confettiBurst(at: point.offset(0, 20), count: ctx.count(16), tone: tone, speed: 240...460, upward: 380,
                      spreadAngle: (CGFloat.pi * 0.3)...(CGFloat.pi * 0.7), ctx: ctx)
        confettiBurst(at: top, count: ctx.count(36), tone: tone, speed: 300...720, ctx: late)
        for i in 0..<14 {
            let angle = CGFloat(i) * 2 * .pi / 14
            let line = FX.spriteLayer(speedLine(), scale: 1.5)
            add(line, to: ctx)
            FX.fly(line, FX.Flight(
                from: top.offset(cos(angle) * 60, sin(angle) * 60), velocity: .polar(angle, 340), gravity: 0,
                duration: 0.24, delay: hold, scales: [1, 0.4], opacities: [1, 1, 0], orientToVelocity: true
            ), base: ctx.base)
        }
    }

    func backspace(at point: CGPoint, ctx: FXContext) {
        // 색종이가 커서로 빨려 들어간다.
        let n = 9
        let spin = FX.randAngle()
        for i in 0..<n {
            let angle = spin + CGFloat(i) * 2 * .pi / CGFloat(n)
            let layer = FX.spriteLayer(confetti(Bit.allCases.randomElement()!, tone: randomTone()), scale: 1.25)
            add(layer, to: ctx)
            let r: CGFloat = FX.rand(48...66)
            let start = point.offset(cos(angle) * r, sin(angle) * r)
            layer.position = start
            let move = CABasicAnimation(keyPath: "position")
            move.fromValue = start
            move.toValue = point
            move.timingFunction = FX.easeInQuad
            let rot = CABasicAnimation(keyPath: "transform.rotation.z")
            rot.byValue = 3.0
            let scale = CABasicAnimation(keyPath: "transform.scale")
            scale.fromValue = 1.1
            scale.toValue = 0.15
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0, 1, 1, 0]
            fade.keyTimes = [0, 0.2, 0.85, 1]
            let group = CAAnimationGroup()
            group.animations = [move, rot, scale, fade]
            group.duration = 0.24
            group.beginTime = ctx.base + Double(i) * 0.008
            group.fillMode = .forwards
            group.isRemovedOnCompletion = false
            layer.add(group, forKey: "suck")
        }
        let ring = FX.spriteLayer(ringSprite(width: 84, height: 84, tone: 0))
        add(ring, to: ctx)
        FX.bloom(ring, at: point, base: ctx.base, duration: 0.26, scales: [1.1, 0.1], opacities: [0, 1, 1, 0], timing: FX.easeInQuad)
    }

    func space(at point: CGPoint, ctx: FXContext) {
        let tone = rampTone(heat: ctx.heat)
        for i in 0..<2 {
            let ring = FX.spriteLayer(ringSprite(width: 120, height: 34, tone: (tone + i) % palette.count))
            add(ring, to: ctx)
            FX.bloom(ring, at: point, base: ctx.base, delay: Double(i) * 0.08, duration: 0.45,
                     scales: [0.2, 1.0 + CGFloat(i) * 0.3], opacities: [1, 1, 0], timing: FX.easeOutQuint)
        }
        for side in [-1.0, 1.0] {
            let layer = FX.spriteLayer(confetti(.circle, tone: randomTone()), scale: 0.7)
            add(layer, to: ctx)
            FX.fly(layer, FX.Flight(
                from: point, velocity: CGVector(dx: side * 150, dy: 190), gravity: -1300, duration: 0.36,
                scales: [1, 0.6], opacities: [1, 1, 0]
            ), base: ctx.base)
        }
    }

    func milestone(_ combo: Int, at point: CGPoint, ctx: FXContext) {
        let tone = palette.count - 2
        let sprite = renderSticker(String(localized: "\(combo) COMBO!"), color: color(tone), size: refSize * 0.75)
        let hold: CFTimeInterval = 0.8
        let (node, top) = popWord(sprite, at: point, rise: 26, scale: 1, hold: hold, tilt: FX.rand(-0.08...0.08), ctx: ctx)
        var late = ctx
        late.delay = hold
        vanish(node.glyph, scales: [1, 1.1, 1.4], duration: 0.2, ctx: late)
        confettiBurst(at: top, count: ctx.count(18), tone: tone, speed: 200...420, ctx: ctx)
        confettiBurst(at: top, count: ctx.count(24), tone: tone, speed: 260...600, ctx: late)
    }

    func embers(from: CGPoint, to: CGPoint, ctx: FXContext) {
        for i in 0..<3 {
            let layer = FX.spriteLayer(sparkle(tone: 3 + i % 3), scale: FX.rand(0.6...1.0))
            add(layer, to: ctx)
            let t = CGFloat(i + 1) / 4
            let p = CGPoint(x: from.x + (to.x - from.x) * t + FX.rand(-14...14), y: from.y + (to.y - from.y) * t)
            FX.fly(layer, FX.Flight(
                from: p, velocity: CGVector(dx: FX.rand(-30...30), dy: FX.rand(40...90)), gravity: 0,
                duration: 0.5, delay: Double(i) * 0.05, spin: 3, scales: [0.3, 1, 0.2], opacities: [1, 1, 0]
            ), base: ctx.base)
        }
    }
}
