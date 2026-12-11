import AppKit
import QuartzCore

/// 글래스: 말랑한 유리 글자. 반투명한 몸통에 위쪽 빛 테두리, 아래쪽 굴절 그늘, 무지갯빛 가장자리가 있다.
/// 터질 때는 비눗방울처럼 부풀었다 사라지며 유리 구슬이 튀고, 무지갯빛 고리가 퍼진다.
/// 빨리 칠수록 얼음빛 → 라벤더 → 복숭아빛으로 물든다.
@MainActor
final class GlassStyle: StyleKit, PopStyle {
    let id = PopStyleID.glass
    let riseHeight: CGFloat = 38
    let tilts = false
    var entrance: GlyphEntrance { .spring }

    private let refSize: CGFloat = 64

    init() {
        super.init(palette: [
            .hex(0x9AD6FF), .hex(0x86C2FF), .hex(0x9CABFF), .hex(0xBB9CFF),
            .hex(0xE99CDC), .hex(0xFFA996), .hex(0xFFCF7A),
        ])
    }

    func toneIndex(heat: CGFloat) -> Int { rampTone(heat: heat, spread: 1) }
    func glyphScale(heat: CGFloat) -> CGFloat { (56 + heat * 10) / refSize }

    private func font(_ size: CGFloat) -> CTFont {
        if let name = fontOverride, let f = NSFont(name: name, size: size) { return f as CTFont }
        let heavy = NSFont.systemFont(ofSize: size, weight: .heavy)
        if let rounded = heavy.fontDescriptor.withDesign(.rounded), let f = NSFont(descriptor: rounded, size: size) {
            return f as CTFont
        }
        return heavy as CTFont
    }

    // MARK: 글자 그림

    func glyph(_ text: String, tone: Int) -> Sprite {
        glyphCache.sprite("\(text)|\(tone)") {
            let path = GlyphArt.safePath(for: text, font: font(refSize))
            return renderGlass(path: path, tint: color(tone), size: refSize, samples: 30)
        }
    }

    /// 유리 한 덩이. 그림자 → 반투명 몸통 → 안쪽 빛·그늘 → 하이라이트 → 무지갯빛 가장자리 → 빛 테두리.
    func renderGlass(path: CGPath, tint c: CGColor, size: CGFloat, samples: Int = 0,
                     content: ((CGContext) -> Void)? = nil) -> Sprite {
        let bb = path.boundingBoxOfPath
        let pad = size * 0.26 + 4
        let canvas = CGSize(width: bb.width + pad * 2, height: bb.height + pad * 2)
        let image = GlyphArt.render(size: canvas) { ctx in
            ctx.translateBy(x: pad - bb.minX, y: pad - bb.minY)
            ctx.setLineJoin(.round)
            // 바닥 그림자: 유리가 떠 있는 느낌. 몸통은 아래에서 따로 칠한다.
            // 밝은 화면에서도 윤곽이 보이도록 바깥에 옅은 색 테두리를 두른다.
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -size * 0.06), blur: size * 0.16, color: CGColor(gray: 0, alpha: 0.36))
            ctx.addPath(path)
            ctx.setLineWidth(size * 0.035)
            ctx.setStrokeColor(c.mixed(with: .black, 0.45).withAlpha(0.32))
            ctx.setFillColor(c.withAlpha(0.3))
            ctx.drawPath(using: .fillStroke)
            ctx.restoreGState()
            // 반투명 몸통: 위는 하얗고 아래로 갈수록 색이 짙어진다.
            ctx.saveGState()
            ctx.addPath(path)
            ctx.clip()
            let body = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                  colors: [c.mixed(with: .black, 0.12).withAlpha(0.78), c.withAlpha(0.55), CGColor(gray: 1, alpha: 0.65)] as CFArray,
                                  locations: [0, 0.5, 1])!
            ctx.drawLinearGradient(body, start: CGPoint(x: 0, y: bb.minY), end: CGPoint(x: 0, y: bb.maxY), options: [])
            ctx.restoreGState()
            // 위쪽 안 가장자리의 빛, 아래쪽 안 가장자리의 굴절 그늘
            Shapes.innerShadow(ctx, path: path, offset: CGSize(width: 0, height: -size * 0.035), blur: size * 0.03,
                               color: CGColor(gray: 1, alpha: 0.95))
            Shapes.innerShadow(ctx, path: path, offset: CGSize(width: size * 0.01, height: size * 0.05), blur: size * 0.07,
                               color: c.mixed(with: .black, 0.4).withAlpha(0.65))
            // 왼쪽 위의 동그란 반사광
            ctx.saveGState()
            ctx.addPath(path)
            ctx.clip()
            let spot = CGPoint(x: bb.minX + bb.width * 0.3, y: bb.minY + bb.height * 0.78)
            let shine = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                   colors: [CGColor(gray: 1, alpha: 0.6), CGColor(gray: 1, alpha: 0)] as CFArray, locations: [0, 1])!
            ctx.drawRadialGradient(shine, startCenter: spot, startRadius: 0, endCenter: spot,
                                   endRadius: max(bb.width, bb.height) * 0.45, options: [])
            ctx.restoreGState()
            content?(ctx)
            // 무지갯빛 가장자리 (빛이 갈라지는 느낌): 하늘색은 왼쪽 위, 분홍은 오른쪽 아래로 살짝 어긋나게
            for (dx, dy, fringe) in [(-0.7, 0.5, CGColor.hex(0x7FE7FF)), (0.7, -0.5, CGColor.hex(0xFF8FD8))] as [(CGFloat, CGFloat, CGColor)] {
                ctx.saveGState()
                ctx.translateBy(x: dx, y: dy)
                ctx.addPath(path)
                ctx.setLineWidth(size * 0.022)
                ctx.setStrokeColor(fringe.withAlpha(0.55))
                ctx.strokePath()
                ctx.restoreGState()
            }
            // 또렷한 빛 테두리
            ctx.addPath(path)
            ctx.setLineWidth(size * 0.016)
            ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.85))
            ctx.strokePath()
        }
        let center = CGPoint(x: bb.midX, y: bb.midY)
        return Sprite(image: image, size: canvas, body: bb.size,
                      samples: samples > 0 ? GlyphArt.samples(in: path, count: samples, center: center) : [])
    }

    // MARK: 모양 그림

    /// 유리 구슬: 그림자, 색이 비치는 몸통, 왼쪽 위의 점 반사광, 빛 테두리.
    private func bead(_ tone: Int, radius r: CGFloat) -> Sprite {
        shapeCache.sprite("bead|\(tone)|\(r)") {
            let c = color(tone)
            let pad = r * 0.7 + 2
            let canvas = CGSize(width: (r + pad) * 2, height: (r + pad) * 2)
            let image = GlyphArt.render(size: canvas) { ctx in
                let center = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
                let circle = CGRect(x: center.x - r, y: center.y - r, width: r * 2, height: r * 2)
                ctx.saveGState()
                ctx.setShadow(offset: CGSize(width: 0, height: -r * 0.25), blur: r * 0.6, color: CGColor(gray: 0, alpha: 0.32))
                ctx.addEllipse(in: circle)
                ctx.setFillColor(c.withAlpha(0.4))
                ctx.fillPath()
                ctx.restoreGState()
                ctx.saveGState()
                ctx.addEllipse(in: circle)
                ctx.clip()
                let body = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB),
                                      colors: [CGColor(gray: 1, alpha: 0.2), c.withAlpha(0.6), c.mixed(with: .black, 0.25).withAlpha(0.8)] as CFArray,
                                      locations: [0, 0.6, 1])!
                ctx.drawRadialGradient(body, startCenter: center.offset(-r * 0.3, r * 0.3), startRadius: 0,
                                       endCenter: center, endRadius: r, options: [.drawsAfterEndLocation])
                ctx.restoreGState()
                ctx.setFillColor(CGColor(gray: 1, alpha: 0.9))
                ctx.fillEllipse(in: CGRect(x: center.x - r * 0.55, y: center.y + r * 0.2, width: r * 0.42, height: r * 0.3))
                ctx.addEllipse(in: circle.insetBy(dx: 0.4, dy: 0.4))
                ctx.setLineWidth(max(0.8, r * 0.12))
                ctx.setStrokeColor(CGColor(gray: 1, alpha: 0.75))
                ctx.strokePath()
            }
            return Sprite(image: image, size: canvas)
        }
    }

    /// 무지갯빛 고리: 둘레를 따라 색이 천천히 바뀐다.
    private func prismRing(width: CGFloat, height: CGFloat, line: CGFloat = 3) -> Sprite {
        shapeCache.sprite("prism|\(width)|\(height)|\(line)") {
            let pad: CGFloat = 12
            let canvas = CGSize(width: width + pad * 2, height: height + pad * 2)
            let image = GlyphArt.render(size: canvas) { ctx in
                let center = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
                let steps = 48
                ctx.setLineWidth(line)
                ctx.setLineCap(.round)
                for i in 0..<steps {
                    let a0 = CGFloat(i) / CGFloat(steps) * 2 * .pi
                    let a1 = CGFloat(i + 1) / CGFloat(steps) * 2 * .pi + 0.02
                    let hue = (CGFloat(i) / CGFloat(steps) + 0.55).truncatingRemainder(dividingBy: 1)
                    let col = NSColor(hue: hue, saturation: 0.38, brightness: 1, alpha: 0.85).cgColor
                    ctx.setShadow(offset: .zero, blur: 5, color: col)
                    ctx.setStrokeColor(col)
                    let path = CGMutablePath()
                    path.addArc(center: .zero, radius: 1, startAngle: a0, endAngle: a1, clockwise: false)
                    var t = CGAffineTransform(translationX: center.x, y: center.y).scaledBy(x: width / 2, y: height / 2)
                    if let scaled = path.copy(using: &t) {
                        ctx.addPath(scaled)
                        ctx.strokePath()
                    }
                }
            }
            return Sprite(image: image, size: canvas)
        }
    }

    private func glint(radius: CGFloat = 9) -> Sprite {
        shapeCache.sprite("glint|\(radius)") {
            let pad = radius * 0.6
            let canvas = CGSize(width: (radius + pad) * 2, height: (radius + pad) * 2)
            let image = GlyphArt.render(size: canvas) { ctx in
                let center = CGPoint(x: canvas.width / 2, y: canvas.height / 2)
                ctx.setShadow(offset: .zero, blur: radius * 0.5, color: CGColor(gray: 1, alpha: 0.9))
                ctx.addPath(Shapes.sparkle(center: center, radius: radius, waist: 0.1))
                ctx.setFillColor(CGColor(gray: 1, alpha: 1))
                ctx.fillPath()
            }
            return Sprite(image: image, size: canvas)
        }
    }

    // MARK: 터지기

    func burst(glyph: CALayer, sprite: Sprite, tone: Int, at center: CGPoint, scale: CGFloat, ctx: FXContext) {
        // 비눗방울처럼 살짝 부풀었다가 톡 사라진다.
        vanish(glyph, scales: [1, 1.1, 1.22], duration: 0.15, ctx: ctx)
        let flash = FX.spriteLayer(Shapes.glowDot(color: color(tone).mixed(with: .white, 0.5), radius: 36, core: 0.3), scale: scale)
        add(flash, to: ctx)
        FX.bloom(flash, at: center, base: ctx.base, delay: ctx.delay, duration: 0.2, scales: [0.5, 1.15], opacities: [0.55, 0])

        let ring = FX.spriteLayer(prismRing(width: 150, height: 150), scale: 0.7 + ctx.heat * 0.4)
        add(ring, to: ctx)
        FX.bloom(ring, at: center, base: ctx.base, delay: ctx.delay, duration: 0.5, scales: [0.18, 1.0], opacities: [1, 0],
                 timing: FX.easeOutQuint)

        // 글자 모양에서 튀어나가는 유리 구슬
        let points = sprite.samples.isEmpty ? [CGPoint.zero] : sprite.samples
        for i in 0..<ctx.count(12) {
            let p = points[i % points.count]
            let from = center.offset(p.x * scale, p.y * scale)
            let away = atan2(p.y, p.x) + FX.rand(-0.5...0.5)
            let t = nearTone(tone)
            let layer = FX.spriteLayer(bead(t, radius: [4, 5.5, 7, 9].randomElement()!), scale: FX.rand(0.8...1.1))
            add(layer, to: ctx)
            FX.fly(layer, FX.Flight(
                from: from, velocity: .polar(away, FX.rand(170...380)).adding(dy: 110), gravity: -760,
                duration: CFTimeInterval.random(in: 0.5...0.8), delay: ctx.delay,
                scales: [1, 0.55], opacities: [1, 1, 0], opacityTimes: [0, 0.65, 1], drag: 2.4
            ), base: ctx.base)
        }
        for i in 0..<2 {
            let layer = FX.spriteLayer(glint(radius: FX.rand(7...11)))
            add(layer, to: ctx)
            let at = center.offset(FX.rand(-0.6...0.6) * sprite.body.width * scale, FX.rand(-0.4...0.7) * sprite.body.height * scale)
            FX.bloom(layer, at: at, base: ctx.base, delay: ctx.delay + 0.04 + Double(i) * 0.08, duration: 0.36,
                     scales: [0, 1, 0], opacities: [1, 1, 0], rotation: (0, 0.7))
        }
    }

    func composeTick(glyph: CALayer, at center: CGPoint, tone: Int, ctx: FXContext) {
        let ring = FX.spriteLayer(prismRing(width: 96, height: 96, line: 2.2))
        add(ring, to: ctx)
        FX.bloom(ring, at: center, base: ctx.base, duration: 0.3, scales: [0.4, 0.95], opacities: [0.8, 0], timing: FX.easeOutQuint)
        for _ in 0..<2 {
            let layer = FX.spriteLayer(bead(tone, radius: 4))
            add(layer, to: ctx)
            FX.fly(layer, FX.Flight(
                from: center, velocity: .polar(FX.randAngle(), FX.rand(120...200)).adding(dy: 60), gravity: -500,
                duration: 0.4, scales: [1, 0.5], opacities: [1, 1, 0], drag: 2
            ), base: ctx.base)
        }
    }

    // MARK: 특수 키

    /// 물방울이 떨어진 수면처럼 고리가 두 번 퍼지고, 구슬이 분수처럼 솟았다 떨어진다.
    func enter(at point: CGPoint, ctx: FXContext) {
        let base = point.offset(0, 8)
        for (i, size) in [(0, CGSize(width: 200, height: 56)), (1, CGSize(width: 140, height: 40))] {
            let ring = FX.spriteLayer(prismRing(width: size.width, height: size.height, line: 2.6))
            add(ring, to: ctx)
            FX.bloom(ring, at: base, base: ctx.base, delay: Double(i) * 0.1, duration: 0.6, scales: [0.1, 1.0], opacities: [1, 0],
                     timing: FX.easeOutQuint)
        }
        let flash = FX.spriteLayer(Shapes.glowDot(color: color(1).mixed(with: .white, 0.5), radius: 30, core: 0.3))
        add(flash, to: ctx)
        FX.bloom(flash, at: base, base: ctx.base, duration: 0.25, scales: [0.4, 1.2], opacities: [0.6, 0])

        let crown = FX.spriteLayer(bead(rampTone(heat: ctx.heat, spread: 1), radius: 13))
        add(crown, to: ctx)
        FX.fly(crown, FX.Flight(
            from: base, velocity: CGVector(dx: FX.rand(-20...20), dy: 520), gravity: -1300, duration: 0.7,
            scales: [0.6, 1, 0.7], opacities: [1, 1, 0], opacityTimes: [0, 0.8, 1]
        ), base: ctx.base)
        for _ in 0..<ctx.count(16) {
            let t = nearTone(rampTone(heat: ctx.heat, spread: 2))
            let layer = FX.spriteLayer(bead(t, radius: [3.5, 5, 6.5, 8].randomElement()!))
            add(layer, to: ctx)
            let angle = .pi / 2 + FX.rand(-0.65...0.65)
            FX.fly(layer, FX.Flight(
                from: base.offset(FX.rand(-10...10), 0), velocity: .polar(angle, FX.rand(330...600)), gravity: -1150,
                duration: CFTimeInterval.random(in: 0.65...0.95), delay: Double.random(in: 0...0.06),
                scales: [1, 0.7], opacities: [1, 1, 0], opacityTimes: [0, 0.75, 1]
            ), base: ctx.base)
        }
    }

    /// 구슬이 커서로 빨려 들고 고리가 오므라든다.
    func backspace(at point: CGPoint, ctx: FXContext) {
        let n = 8
        let spin = FX.randAngle()
        for i in 0..<n {
            let angle = spin + CGFloat(i) * 2 * .pi / CGFloat(n)
            let layer = FX.spriteLayer(bead(2, radius: 4.5))
            add(layer, to: ctx)
            let start = point.offset(cos(angle) * 48, sin(angle) * 48)
            layer.position = start
            FX.play(layer, [
                FX.keyframes("position", [start, point], timing: FX.easeInQuad),
                FX.keyframes("transform.scale", [1, 0.4]),
                FX.keyframes("opacity", [0, 1, 0], times: [0, 0.35, 1]),
            ], base: ctx.base, duration: 0.24)
        }
        let ring = FX.spriteLayer(prismRing(width: 104, height: 104, line: 2.2))
        add(ring, to: ctx)
        FX.bloom(ring, at: point, base: ctx.base, duration: 0.24, scales: [1.0, 0.1], opacities: [0, 1, 0], timing: FX.easeInQuad)
    }

    func space(at point: CGPoint, ctx: FXContext) {
        for i in 0..<2 {
            let ring = FX.spriteLayer(prismRing(width: 130, height: 30, line: 2))
            add(ring, to: ctx)
            FX.bloom(ring, at: point, base: ctx.base, delay: Double(i) * 0.08, duration: 0.5,
                     scales: [0.15, 1.0 + CGFloat(i) * 0.25], opacities: [0.9, 0], timing: FX.easeOutQuint)
        }
    }

    /// 유리 알약 배지 안에 콤보 숫자를 띄운다.
    func milestone(_ combo: Int, at point: CGPoint, ctx: FXContext) {
        let tone = 3
        let font = NSFont.systemFont(ofSize: 22, weight: .heavy)
        let text = NSAttributedString(string: String(localized: "\(combo) COMBO"), attributes: [
            .font: font, .foregroundColor: NSColor.white,
        ])
        let line = CTLineCreateWithAttributedString(text)
        let textBounds = CTLineGetBoundsWithOptions(line, .useGlyphPathBounds)
        let pill = CGRect(x: 0, y: 0, width: textBounds.width + 40, height: 46)
        let path = CGPath(roundedRect: pill, cornerWidth: 23, cornerHeight: 23, transform: nil)
        let sprite = renderGlass(path: path, tint: color(tone), size: 46) { ctx in
            ctx.saveGState()
            ctx.setShadow(offset: CGSize(width: 0, height: -1), blur: 3, color: CGColor(gray: 0, alpha: 0.35))
            ctx.textPosition = CGPoint(x: pill.midX - textBounds.width / 2 - textBounds.minX,
                                       y: pill.midY - textBounds.height / 2 - textBounds.minY)
            CTLineDraw(line, ctx)
            ctx.restoreGState()
        }
        let layer = FX.spriteLayer(sprite)
        add(layer, to: ctx)
        layer.position = point
        FX.play(layer, [
            FX.keyframes("transform.scale", [0.55, 1.08, 0.98, 1, 1, 1.04], times: [0, 0.14, 0.24, 0.32, 0.85, 1]),
            FX.keyframes("opacity", [0, 1, 1, 0], times: [0, 0.08, 0.85, 1]),
            FX.keyframes("position.y", [point.y - 10, point.y, point.y + 14], times: [0, 0.2, 1]),
        ], base: ctx.base, duration: 1.3)
        let ring = FX.spriteLayer(prismRing(width: pill.width + 70, height: 80, line: 2.4))
        add(ring, to: ctx)
        FX.bloom(ring, at: point, base: ctx.base, duration: 0.55, scales: [0.3, 1.05], opacities: [1, 0], timing: FX.easeOutQuint)
    }

    /// 빨리 칠 때 글자 뒤로 작은 거품이 올라간다.
    func embers(from: CGPoint, to: CGPoint, ctx: FXContext) {
        for i in 0..<3 {
            let layer = FX.spriteLayer(bead(4 + i % 2, radius: FX.rand(3...4.5)))
            add(layer, to: ctx)
            let t = CGFloat(i) / 3
            let p = CGPoint(x: from.x + (to.x - from.x) * t + FX.rand(-10...10), y: from.y + (to.y - from.y) * t)
            FX.fly(layer, FX.Flight(
                from: p, velocity: CGVector(dx: FX.rand(-20...20), dy: FX.rand(50...90)), gravity: 40,
                duration: 0.6, delay: Double(i) * 0.05, scales: [0.6, 1], opacities: [1, 1, 0]
            ), base: ctx.base)
        }
    }
}
