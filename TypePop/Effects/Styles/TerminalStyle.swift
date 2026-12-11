import AppKit
import QuartzCore

/// 터미널: 형광 모니터 글자. 고정폭 글꼴에 주사선과 색 번짐이 있고,
/// 터질 때는 지지직 어긋났다가 0과 1, 괄호 같은 코드 조각으로 흩어진다.
/// 빨리 칠수록 초록 → 연두 → 호박색 → 빨강(경고)으로 달아오른다.
@MainActor
final class TerminalStyle: StyleKit, PopStyle {
    let id = PopStyleID.terminal
    let riseHeight: CGFloat = 34
    let tilts = false
    var entrance: GlyphEntrance { .snap }

    private let refSize: CGFloat = 60
    private static let bits = ["0", "1", "0", "1", "{", "}", ";", "<", ">", "/", "=", "*", "#", "$", "_", "(", ")", "[", "]", "&", "|", "~"]

    init() {
        super.init(palette: [
            .hex(0x5CFFA0), .hex(0x3DFF7A), .hex(0x8CFF4A), .hex(0xCBFF3D),
            .hex(0xFFD23D), .hex(0xFFA53D), .hex(0xFF5F57),
        ])
    }

    func toneIndex(heat: CGFloat) -> Int { rampTone(heat: heat, spread: 1) }
    func glyphScale(heat: CGFloat) -> CGFloat { (52 + heat * 10) / refSize }

    private func font(_ size: CGFloat) -> CTFont {
        for name in [fontOverride, PopStyleID.terminal.defaultFont].compactMap({ $0 }) {
            if let f = NSFont(name: name, size: size) { return f as CTFont }
        }
        return NSFont.monospacedSystemFont(ofSize: size, weight: .bold) as CTFont
    }

    // MARK: 글자 그림

    func glyph(_ text: String, tone: Int) -> Sprite {
        glyphCache.sprite("\(text)|\(tone)") { renderTerm(text, color: color(tone), size: refSize).sprite }
    }

    /// 형광 글자. 넓은 번짐 → 빨강·파랑 색 어긋남 → 하얗게 달아오른 몸통 → 주사선 순서로 그린다.
    /// stops는 글자 하나하나가 끝나는 x 위치(그림 왼쪽 기준)라 한 글자씩 찍어 보일 때 쓴다.
    func renderTerm(_ text: String, color: CGColor, size: CGFloat, scanlines: Bool = true) -> (sprite: Sprite, stops: [CGFloat]) {
        let font = font(size)
        let path = GlyphArt.safePath(for: text, font: font)
        let bb = path.boundingBoxOfPath
        let glow = size * 0.3
        let pad = glow + 3
        let canvas = CGSize(width: bb.width + pad * 2, height: bb.height + pad * 2)
        let image = GlyphArt.render(size: canvas) { ctx in
            ctx.translateBy(x: pad - bb.minX, y: pad - bb.minY)
            ctx.setLineJoin(.round)
            // 짙은 외곽선: 어두운 화면에서는 번짐에 묻히고, 밝은 화면에서는 글자 모양을 잡아 준다.
            ctx.saveGState()
            ctx.addPath(path)
            ctx.setLineWidth(size * 0.07)
            ctx.setStrokeColor(color.mixed(with: .black, 0.72).withAlpha(0.85))
            ctx.strokePath()
            ctx.restoreGState()
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: glow, color: color.withAlpha(0.75))
            ctx.addPath(path)
            ctx.setFillColor(color.withAlpha(0.45))
            ctx.fillPath()
            ctx.restoreGState()
            for (dx, fringe) in [(-size * 0.024, CGColor.hex(0xFF3B6B)), (size * 0.024, CGColor.hex(0x3BA8FF))] {
                ctx.saveGState()
                ctx.translateBy(x: dx, y: 0)
                ctx.addPath(path)
                ctx.setFillColor(fringe.withAlpha(0.5))
                ctx.fillPath()
                ctx.restoreGState()
            }
            ctx.saveGState()
            ctx.setShadow(offset: .zero, blur: size * 0.07, color: color)
            ctx.addPath(path)
            ctx.setFillColor(color.mixed(with: .white, 0.42))
            ctx.fillPath()
            ctx.restoreGState()
            if scanlines {
                ctx.saveGState()
                ctx.addPath(path)
                ctx.clip()
                ctx.setFillColor(CGColor(gray: 0, alpha: 0.3))
                let step = max(2.5, size * 0.055)
                var y = bb.minY
                while y < bb.maxY {
                    ctx.fill(CGRect(x: bb.minX - 2, y: y, width: bb.width + 4, height: step * 0.42))
                    y += step
                }
                ctx.restoreGState()
            }
        }
        // 글자 경계: 줄 안에서 각 글자가 끝나는 자리
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font]))
        var stops: [CGFloat] = []
        var index = text.startIndex
        while index < text.endIndex {
            index = text.index(after: index)
            let utf16 = text.utf16.distance(from: text.startIndex, to: index)
            let x = CTLineGetOffsetForStringIndex(line, utf16, nil)
            stops.append(pad - bb.minX + min(x, bb.maxX))
        }
        return (Sprite(image: image, size: canvas, body: bb.size), stops)
    }

    // MARK: 모양 그림

    private func bit(_ text: String, _ tone: Int, size: CGFloat = 20) -> Sprite {
        shapeCache.sprite("bit|\(text)|\(tone)|\(size)") { renderTerm(text, color: color(tone), size: size, scanlines: false).sprite }
    }

    /// 가로로 긴 형광 줄 (주사선 훑기, 화면 꺼짐).
    private func scanBar(_ tone: Int, width: CGFloat = 90, height: CGFloat = 2.5) -> Sprite {
        shapeCache.sprite("bar|\(tone)|\(width)|\(height)") {
            let c = color(tone)
            let pad: CGFloat = 8
            let canvas = CGSize(width: width + pad * 2, height: height + pad * 2)
            let image = GlyphArt.render(size: canvas) { ctx in
                let r = CGRect(x: pad, y: pad, width: width, height: height)
                ctx.setShadow(offset: .zero, blur: 6, color: c)
                ctx.addPath(CGPath(roundedRect: r, cornerWidth: height / 2, cornerHeight: height / 2, transform: nil))
                ctx.clip()
                let colors = [c.withAlpha(0), c.mixed(with: .white, 0.6), c.withAlpha(0)] as CFArray
                let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: colors, locations: [0, 0.5, 1])!
                ctx.drawLinearGradient(gradient, start: CGPoint(x: r.minX, y: 0), end: CGPoint(x: r.maxX, y: 0), options: [])
            }
            return Sprite(image: image, size: canvas)
        }
    }

    private func block(_ tone: Int, size: CGFloat) -> Sprite {
        shapeCache.sprite("block|\(tone)|\(size)") {
            let c = color(tone)
            let w = size * 0.55, h = size * 0.82
            let pad = size * 0.25
            let canvas = CGSize(width: w + pad * 2, height: h + pad * 2)
            let image = GlyphArt.render(size: canvas) { ctx in
                ctx.setShadow(offset: .zero, blur: size * 0.2, color: c.withAlpha(0.8))
                ctx.setFillColor(c.mixed(with: .white, 0.3))
                ctx.fill(CGRect(x: pad, y: pad, width: w, height: h))
            }
            return Sprite(image: image, size: canvas)
        }
    }

    // MARK: 터지기

    func burst(glyph: CALayer, sprite: Sprite, tone: Int, at center: CGPoint, scale: CGFloat, ctx: FXContext) {
        // 원래 글자는 숨기고, 가로로 자른 조각들이 지지직 어긋나다 꺼진다.
        vanish(glyph, scales: [1, 1], duration: 0.02, ctx: ctx, discrete: true)
        glitch(sprite, at: center, scale: scale, rows: 6, ctx: ctx)

        // 훑고 지나가는 주사선
        let bar = FX.spriteLayer(scanBar(tone, width: sprite.body.width * scale + 50))
        add(bar, to: ctx)
        bar.position = center
        FX.play(bar, [
            FX.keyframes("transform.scale.x", [0.2, 1.25]),
            FX.keyframes("position.y", [center.y + sprite.body.height * scale * 0.5, center.y - sprite.body.height * scale * 0.5]),
            FX.keyframes("opacity", [1, 1, 0], times: [0, 0.6, 1]),
        ], base: ctx.base, delay: ctx.delay, duration: 0.16, timing: CAMediaTimingFunction(name: .easeIn))

        // 코드 조각: 글자 몸통에서 튀어나와 떠올랐다가 깜빡이며 사라진다.
        var later = ctx
        later.delay += 0.06
        for _ in 0..<ctx.count(7) {
            let t = nearTone(tone)
            let layer = FX.spriteLayer(bit(Self.bits.randomElement()!, t), scale: FX.rand(0.75...1.15) * min(1.2, scale * 1.3))
            add(layer, to: later)
            let from = center.offset(FX.rand(-0.4...0.4) * sprite.body.width * scale, FX.rand(-0.4...0.4) * sprite.body.height * scale)
            FX.fly(layer, FX.Flight(
                from: from, velocity: .polar(FX.randAngle(), FX.rand(70...200)).adding(dy: 110), gravity: -260,
                duration: CFTimeInterval.random(in: 0.6...0.9), delay: later.delay,
                scales: [1, 0.9], drag: 2.2, blinkOut: true
            ), base: ctx.base)
        }
    }

    /// 그림을 가로 줄로 잘라 줄마다 다르게 옆으로 밀었다가 차례로 꺼뜨린다.
    private func glitch(_ sprite: Sprite, at center: CGPoint, scale: CGFloat, rows: Int, ctx: FXContext, duration: CFTimeInterval = 0.2) {
        let w = sprite.size.width * scale
        let h = sprite.size.height * scale
        for r in 0..<rows {
            let rect = CGRect(x: 0, y: CGFloat(r) / CGFloat(rows), width: 1, height: 1 / CGFloat(rows))
            let slice = CALayer()
            slice.actions = FX.noActions
            slice.contents = sprite.image
            slice.contentsRect = rect
            slice.bounds = CGRect(x: 0, y: 0, width: w, height: h / CGFloat(rows))
            slice.opacity = 0
            ctx.container.addSublayer(slice)
            slice.position = center.offset(0, (rect.midY - 0.5) * h)
            let jump = { FX.rand(4...18) * (Bool.random() ? 1 : -1) * min(1.4, scale * 1.5) }
            let off = Double.random(in: 0.45...0.85)
            FX.play(slice, [
                FX.steps("position.x", [center.x, center.x + jump(), center.x, center.x + jump(), center.x + jump() * 1.6],
                         times: [0, 0.15, 0.35, 0.5, 0.7]),
                FX.steps("opacity", [1, 0.5, 1, 0], times: [0, 0.25, 0.4, off]),
            ], base: ctx.base, delay: ctx.delay, duration: duration)
        }
    }

    func composeTick(glyph: CALayer, at center: CGPoint, tone: Int, ctx: FXContext) {
        let layer = FX.spriteLayer(bit(Self.bits.randomElement()!, tone, size: 16))
        add(layer, to: ctx)
        FX.fly(layer, FX.Flight(
            from: center.offset(FX.rand(-20...20), 14), velocity: CGVector(dx: FX.rand(-40...40), dy: FX.rand(80...140)),
            gravity: -120, duration: 0.45, scales: [1, 0.9], blinkOut: true
        ), base: ctx.base)
    }

    // MARK: 특수 키

    /// 커서 위에 결과 한 줄이 한 글자씩 찍히고, 네모 커서가 깜빡이다 지지직 꺼진다.
    func enter(at point: CGPoint, ctx: FXContext) {
        let hot = ctx.heat > 0.7
        let lines = hot
            ? [String(localized: "✓ deployed"), "$ git push", "$ sudo !!", "$ rm -rf node_modules", "ship it"]
            : [String(localized: "✓ build passed"), "exit 0", "200 OK", "LGTM", String(localized: "✓ tests passed"), "0 warnings"]
        let tone = hot ? 4 : rampTone(heat: ctx.heat * 0.4, spread: 1)
        typeLine(lines.randomElement()!, tone: tone, at: point.offset(-14, 86), size: refSize * 0.5, ctx: ctx, hold: 0.55)

        let bar = FX.spriteLayer(scanBar(tone, width: 70))
        add(bar, to: ctx)
        FX.bloom(bar, at: point.offset(0, 10), base: ctx.base, duration: 0.18, scales: [0.3, 1.2], opacities: [1, 0])
    }

    /// left는 줄 왼쪽 끝, 세로는 가운데 기준.
    private func typeLine(_ text: String, tone: Int, at left: CGPoint, size: CGFloat, ctx: FXContext,
                          hold: CFTimeInterval, perChar: CFTimeInterval = 0.032) {
        let (sprite, stops) = renderTerm(text, color: color(tone), size: size)
        let lineLayer = FX.spriteLayer(sprite, hiddenUntilAnimated: false)
        lineLayer.anchorPoint = CGPoint(x: 0, y: 0.5)
        lineLayer.position = left
        let mask = CALayer()
        mask.actions = FX.noActions
        mask.backgroundColor = CGColor(gray: 0, alpha: 1)
        mask.anchorPoint = .zero
        mask.bounds = CGRect(x: 0, y: 0, width: 0, height: sprite.size.height)
        mask.position = .zero
        lineLayer.mask = mask
        add(lineLayer, to: ctx)

        let n = stops.count
        let typing = perChar * CFTimeInterval(n)
        let total = typing + hold + 0.14
        let pad = sprite.size.width - sprite.body.width
        let widths: [Any] = [CGFloat(0)] + stops.enumerated().map { i, x in i == n - 1 ? sprite.size.width : x + pad * 0.1 }
        let times = (0...n).map { Double($0) * perChar / total }
        FX.play(mask, [FX.steps("bounds.size.width", widths, times: times)], base: ctx.base, duration: total)
        let out = (typing + hold) / total
        FX.play(lineLayer, [FX.steps("opacity", [1, 0.3, 1, 0], times: [0, out, out + 0.04 / total, out + 0.08 / total])],
                base: ctx.base, duration: total)

        // 네모 커서: 찍히는 글자를 따라가다 다 찍으면 깜빡인다.
        let cursor = FX.spriteLayer(block(tone, size: size))
        add(cursor, to: ctx)
        let blockW = size * 0.55
        let xs: [Any] = [left.x + blockW] + stops.map { left.x + $0 + blockW * 0.7 }
        cursor.position = left
        let blinkStart = typing / total
        let blinkStep = 0.12 / total
        let blink: [Any] = [Float(1), Float(0), Float(1), Float(0), Float(1), Float(0)]
        let blinkTimes = [0, blinkStart + blinkStep, blinkStart + blinkStep * 2, blinkStart + blinkStep * 3,
                          blinkStart + blinkStep * 4, out]
        FX.play(cursor, [
            FX.steps("position.x", xs, times: times),
            FX.steps("opacity", blink, times: blinkTimes.map { min($0, 0.999) }),
        ], base: ctx.base, duration: total)
    }

    /// 브라운관이 꺼지듯 빛 막대가 납작해졌다가 점이 되어 사라진다.
    func backspace(at point: CGPoint, ctx: FXContext) {
        let tone = 6
        let bar = FX.spriteLayer(scanBar(tone, width: 44, height: 4))
        add(bar, to: ctx)
        bar.position = point
        FX.play(bar, [
            FX.keyframes("transform.scale.y", [7, 1, 1], times: [0, 0.45, 1]),
            FX.keyframes("transform.scale.x", [1, 1, 0.04], times: [0, 0.45, 1]),
            FX.keyframes("opacity", [0.8, 1, 1], times: [0, 0.3, 1]),
        ], base: ctx.base, duration: 0.2, timing: CAMediaTimingFunction(name: .easeIn))
        let dot = FX.spriteLayer(Shapes.glowDot(color: color(tone), radius: 9))
        add(dot, to: ctx)
        FX.bloom(dot, at: point, base: ctx.base, delay: 0.18, duration: 0.2, scales: [1, 0.3], opacities: [1, 0])
    }

    /// 편집기의 '공백 보이기'처럼 가운뎃점이 잠깐 떴다가 사라진다.
    func space(at point: CGPoint, ctx: FXContext) {
        let layer = FX.spriteLayer(bit("·", 0, size: 34))
        add(layer, to: ctx)
        layer.position = point
        FX.play(layer, [
            FX.steps("opacity", [1, 0.4, 1], times: [0, 0.1, 0.2]),
            FX.keyframes("position.y", [point.y, point.y + 6]),
        ], base: ctx.base, duration: 0.45)
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1
        fade.toValue = 0
        fade.beginTime = ctx.base + 0.3
        fade.duration = 0.15
        fade.fillMode = .forwards
        fade.isRemovedOnCompletion = false
        layer.add(fade, forKey: "fade")
    }

    /// 진행 막대가 찍히며 차오른다: [██████████] 100 콤보
    func milestone(_ combo: Int, at point: CGPoint, ctx: FXContext) {
        let text = "[\(String(repeating: "█", count: 8))] " + String(localized: "\(combo) combo")
        let size = refSize * 0.36
        let (sprite, _) = renderTerm(text, color: color(4), size: size)
        typeLine(text, tone: 4, at: point.offset(-sprite.size.width / 2, 0), size: size, ctx: ctx, hold: 0.6, perChar: 0.026)
    }

    func embers(from: CGPoint, to: CGPoint, ctx: FXContext) {
        for i in 0..<3 {
            let layer = FX.spriteLayer(bit(["0", "1"].randomElement()!, 4 + i % 2, size: 14))
            add(layer, to: ctx)
            let t = CGFloat(i) / 3
            let p = CGPoint(x: from.x + (to.x - from.x) * t + FX.rand(-12...12), y: from.y + (to.y - from.y) * t)
            FX.fly(layer, FX.Flight(
                from: p, velocity: CGVector(dx: FX.rand(-20...20), dy: FX.rand(50...90)), gravity: 0,
                duration: 0.55, delay: Double(i) * 0.05, scales: [1, 0.9], blinkOut: true
            ), base: ctx.base)
        }
    }
}
