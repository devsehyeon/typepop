import AppKit
import QuartzCore

/// 픽셀: 옛날 오락실 게임 같은 도트 글자. 터질 때 글자가 자기 픽셀 조각으로 와르르 흩어진다.
@MainActor
final class PixelStyle: StyleKit, PopStyle {
    let id = PopStyleID.pixel
    let riseHeight: CGFloat = 40
    let tilts = false

    private let ink = CGColor.hex(0x14142B)
    private let fontName = "AppleSDGothicNeo-ExtraBold"
    private let pixelFont: CGFloat = 18

    init() {
        super.init(palette: [
            .hex(0x3CBCFC), .hex(0x00D8B0), .hex(0x6EE04A),
            .hex(0xF8D820), .hex(0xFC9838), .hex(0xF83800), .hex(0xE8208C),
        ])
    }

    func toneIndex(heat: CGFloat) -> Int { rampTone(heat: heat) }
    /// 글자 한 픽셀이 화면에서 몇 pt인지. 레티나에서 깔끔하게 0.5pt 단위로 맞춘다.
    func glyphScale(heat: CGFloat) -> CGFloat { ((2.5 + heat * 1.0) * 2).rounded() / 2 }

    // MARK: 글자 그림

    func glyph(_ text: String, tone: Int) -> Sprite {
        glyphCache.sprite("\(text)|\(tone)") { renderPixel(text, color: color(tone), fontSize: pixelFont) }
    }

    func renderPixel(_ text: String, color: CGColor, fontSize: CGFloat) -> Sprite {
        let font = GlyphArt.font(named: fontName, size: fontSize)
        let path = GlyphArt.safePath(for: text, font: font)
        let bb = path.boundingBoxOfPath.integral
        let margin = 2
        let w = Int(bb.width) + margin * 2 + 1
        let h = Int(bb.height) + margin * 2 + 1

        // 1) 부드럽게 그린 뒤 절반 넘게 덮인 칸만 픽셀로 친다.
        //    (안티에일리어싱을 끄고 그리면 획이 한 칸씩 두꺼워져 한글 속 빈칸이 사라진다.)
        let mask = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                             space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        mask.setShouldAntialias(true)
        mask.translateBy(x: CGFloat(margin) - bb.minX, y: CGFloat(margin) - bb.minY)
        mask.addPath(path)
        mask.setFillColor(gray: 1, alpha: 1)
        mask.fillPath()
        let data = mask.data!.assumingMemoryBound(to: UInt8.self)
        // 메모리의 첫 줄이 그림의 맨 위다. filled(x, y)의 y는 아래가 0.
        func filled(_ x: Int, _ y: Int) -> Bool {
            guard x >= 0, y >= 0, x < w, y < h else { return false }
            return data[(h - 1 - y) * w + x] > 127
        }

        // 2) 색칠: 몸통(위 밝게, 아래 어둡게) + 1픽셀 외곽선 + 오른쪽 아래 그림자.
        let light = color.mixed(with: .white, 0.38)
        let dark = color.mixed(with: .black, 0.28)
        let shadow = ink.withAlpha(0.38)
        var cells: [PixelCell] = []
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        func put(_ x: Int, _ y: Int, _ c: CGColor) {
            let comps = c.converted(to: CGColorSpace(name: CGColorSpace.sRGB)!, intent: .defaultIntent, options: nil)?.components ?? [0, 0, 0, 1]
            let a = comps.count > 3 ? comps[3] : 1
            let i = ((h - 1 - y) * w + x) * 4
            pixels[i] = UInt8(comps[0] * a * 255)
            pixels[i + 1] = UInt8(comps[1] * a * 255)
            pixels[i + 2] = UInt8(comps[2] * a * 255)
            pixels[i + 3] = UInt8(a * 255)
        }
        func outlined(_ x: Int, _ y: Int) -> Bool {
            if filled(x, y) { return true }
            for dx in -1...1 { for dy in -1...1 where filled(x + dx, y + dy) { return true } }
            return false
        }
        for y in 0..<h {
            for x in 0..<w {
                if filled(x, y) {
                    let c = !filled(x, y + 1) ? light : (!filled(x, y - 1) ? dark : color)
                    put(x, y, c)
                    cells.append(PixelCell(x: x, y: y, color: c))
                } else if outlined(x, y) {
                    put(x, y, ink)
                    cells.append(PixelCell(x: x, y: y, color: ink))
                } else if outlined(x - 1, y + 1) {
                    put(x, y, shadow)
                }
            }
        }
        let provider = CGDataProvider(data: Data(pixels) as CFData)!
        let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                            provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
        var sprite = Sprite(image: image, size: CGSize(width: w, height: h), body: CGSize(width: w, height: h))
        sprite.pixelated = true
        sprite.cells = cells
        sprite.cellGrid = (w, h)
        return sprite
    }

    // MARK: 모양

    private func block(_ size: CGFloat, _ c: CGColor) -> CALayer {
        FX.solidLayer(size: CGSize(width: size, height: size), color: c)
    }

    /// 다섯 칸짜리 반짝이 (+ 모양).
    private func twinkle(_ tone: Int) -> Sprite {
        shapeCache.sprite("twinkle|\(tone)") {
            let c = color(tone).mixed(with: .white, 0.5)
            var pixels = [UInt8](repeating: 0, count: 5 * 5 * 4)
            for (x, y) in [(2, 0), (2, 1), (0, 2), (1, 2), (2, 2), (3, 2), (4, 2), (2, 3), (2, 4)] {
                let comps = c.components ?? [1, 1, 1, 1]
                let i = (y * 5 + x) * 4
                let center = x == 2 && y == 2
                pixels[i] = center ? 255 : UInt8(comps[0] * 255)
                pixels[i + 1] = center ? 255 : UInt8(comps[1] * 255)
                pixels[i + 2] = center ? 255 : UInt8(comps[2] * 255)
                pixels[i + 3] = 255
            }
            let image = CGImage(width: 5, height: 5, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: 20,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                provider: CGDataProvider(data: Data(pixels) as CFData)!, decode: nil,
                                shouldInterpolate: false, intent: .defaultIntent)!
            var s = Sprite(image: image, size: CGSize(width: 5, height: 5))
            s.pixelated = true
            return s
        }
    }

    // MARK: 터지기

    func burst(glyph: CALayer, sprite: Sprite, tone: Int, at center: CGPoint, scale: CGFloat, ctx: FXContext) {
        // 글자는 한 번 하얗게 깜빡이고 픽셀 조각으로 바뀐다.
        let blink = FX.steps("opacity", [1, 0.3, 1, 0], times: [0, 0.25, 0.5, 0.75])
        blink.duration = 0.12
        blink.beginTime = ctx.base + ctx.delay
        blink.fillMode = .forwards
        blink.isRemovedOnCompletion = false
        glyph.add(blink, forKey: "vanish")
        shatterCells(sprite, at: center, scale: scale, ctx: ctx, delay: ctx.delay + 0.09, speed: 130...360)

        // 여덟 방향 불꽃
        var late = ctx
        late.delay += 0.09
        radialBlocks(at: center, count: 8, size: scale * 2, speed: 320, color: color(tone).mixed(with: .white, 0.4), ctx: late)
        for _ in 0..<ctx.count(3) {
            let tw = FX.spriteLayer(twinkle(tone), scale: scale)
            add(tw, to: ctx)
            let p = center.offset(FX.rand(-34...34), FX.rand(-26...30))
            FX.bloom(tw, at: p, base: ctx.base, delay: late.delay + Double.random(in: 0...0.15), duration: 0.24,
                     scales: [0.6, 1.2, 0.6], opacities: [1, 1, 0], discrete: true)
        }
    }

    /// 글자 그림을 2×2 픽셀 덩어리로 나눠 흩뿌린다.
    private func shatterCells(_ sprite: Sprite, at center: CGPoint, scale: CGFloat, ctx: FXContext,
                              delay: CFTimeInterval, speed: ClosedRange<CGFloat>, chunk: Int = 2) {
        guard !sprite.cells.isEmpty else { return }
        var blocks: [Int: (x: Int, y: Int, color: CGColor, solid: Bool)] = [:]
        let gridW = sprite.cellGrid.w
        for cell in sprite.cells {
            let bx = cell.x / chunk, by = cell.y / chunk
            let key = by * (gridW + 1) + bx
            // 외곽선(검은 칸)은 흩뿌리면 먼지처럼 보여서 색 있는 칸만 날린다.
            if cell.color == ink { continue }
            if blocks[key] != nil { continue }
            blocks[key] = (bx, by, cell.color, true)
        }
        let w = CGFloat(sprite.cellGrid.w), h = CGFloat(sprite.cellGrid.h)
        let size = scale * CGFloat(chunk)
        for b in blocks.values {
            let local = CGPoint(
                x: (CGFloat(b.x * chunk) + CGFloat(chunk) / 2 - w / 2) * scale,
                y: (CGFloat(b.y * chunk) + CGFloat(chunk) / 2 - h / 2) * scale
            )
            let layer = block(size, b.color)
            add(layer, to: ctx)
            let len = max(1, hypot(local.x, local.y))
            let dir = CGVector(dx: local.x / len, dy: local.y / len)
            let s = FX.rand(speed) * (1 + ctx.heat * 0.3)
            FX.fly(layer, FX.Flight(
                from: center.offset(local.x, local.y),
                velocity: CGVector(dx: dir.dx * s + FX.rand(-40...40), dy: dir.dy * s + FX.rand(150...260)),
                gravity: -1700, duration: CFTimeInterval.random(in: 0.42...0.68), delay: delay,
                scales: [1, 1], blinkOut: true
            ), base: ctx.base)
        }
    }

    private func radialBlocks(at center: CGPoint, count: Int, size: CGFloat, speed: CGFloat, color c: CGColor,
                              ctx: FXContext, duration: CFTimeInterval = 0.24) {
        for i in 0..<count {
            let angle = CGFloat(i) * 2 * .pi / CGFloat(count)
            let layer = block(size, c)
            add(layer, to: ctx)
            FX.fly(layer, FX.Flight(
                from: center.offset(cos(angle) * 16, sin(angle) * 16), velocity: .polar(angle, speed), gravity: 0,
                duration: duration, delay: ctx.delay, scales: [1, 0.5], opacities: [1, 1, 0], drag: 2
            ), base: ctx.base)
        }
    }

    func composeTick(glyph: CALayer, at center: CGPoint, tone: Int, ctx: FXContext) {
        for corner in [(-1.0, 1.0), (1.0, 1.0), (-1.0, -1.0), (1.0, -1.0)] {
            let layer = block(5, color(tone).mixed(with: .white, 0.4))
            add(layer, to: ctx)
            let start = center.offset(corner.0 * 24, corner.1 * 22)
            FX.bloom(layer, at: start, base: ctx.base, duration: 0.16, scales: [1, 1.4, 0.6], opacities: [1, 1, 0], discrete: true)
        }
    }

    // MARK: 특수 키

    func enter(at point: CGPoint, ctx: FXContext) {
        let tone = rampTone(heat: max(ctx.heat, 0.5))
        let words = ctx.heat > 0.7 ? AppLanguage.bigWords : AppLanguage.smallWords
        let sprite = renderPixel(words.randomElement()!, color: color(tone), fontSize: pixelFont)
        let scale: CGFloat = ctx.heat > 0.5 ? 5 : 4.5
        let hold: CFTimeInterval = 0.5
        let (node, top) = popWord(sprite, at: point, rise: 62, scale: scale, hold: hold, tilt: 0, ctx: ctx)
        _ = node
        var late = ctx
        late.delay = hold
        let blink = FX.steps("opacity", [1, 0], times: [0, 0.5])
        blink.duration = 0.04
        blink.beginTime = ctx.base + hold
        blink.fillMode = .forwards
        blink.isRemovedOnCompletion = false
        node.glyph.add(blink, forKey: "vanish")
        shatterCells(sprite, at: top, scale: scale, ctx: ctx, delay: hold, speed: 220...560)
        // 픽셀 충격파: 정사각형 고리가 두 겹으로 퍼진다.
        radialBlocks(at: top, count: 16, size: 8, speed: 520, color: color(tone).mixed(with: .white, 0.5), ctx: late, duration: 0.32)
        var later = late
        later.delay += 0.08
        radialBlocks(at: top, count: 12, size: 6, speed: 380, color: color((tone + 3) % palette.count), ctx: later, duration: 0.32)
        // 튀어 오를 때 바닥에서 튀는 불티
        for _ in 0..<ctx.count(10) {
            let layer = block(5, color(randomTone()))
            add(layer, to: ctx)
            FX.fly(layer, FX.Flight(
                from: point, velocity: CGVector(dx: FX.rand(-160...160), dy: FX.rand(260...480)), gravity: -1500,
                duration: CFTimeInterval.random(in: 0.5...0.75), scales: [1, 1], blinkOut: true
            ), base: ctx.base)
        }
    }

    func backspace(at point: CGPoint, ctx: FXContext) {
        let n = 8
        for i in 0..<n {
            let angle = CGFloat(i) * 2 * .pi / CGFloat(n) + .pi / 8
            let layer = block(6, color(i % 2 == 0 ? 0 : 2))
            add(layer, to: ctx)
            // 네 칸 만에 커서로 끌려온다 (뚝뚝 끊기는 옛날 게임 움직임).
            let move = FX.steps("position", [48, 34, 21, 9, 0].map { r in NSValue(point: point.offset(cos(angle) * r, sin(angle) * r)) })
            let fade = FX.steps("opacity", [1, 0], times: [0, 0.8])
            let group = CAAnimationGroup()
            group.animations = [move, fade]
            group.duration = 0.22
            group.beginTime = ctx.base
            group.fillMode = .forwards
            group.isRemovedOnCompletion = false
            layer.add(group, forKey: "suck")
        }
        let core = block(10, .white)
        core.borderColor = ink
        core.borderWidth = 2
        add(core, to: ctx)
        FX.bloom(core, at: point, base: ctx.base, delay: 0.18, duration: 0.12, scales: [1, 1.5, 0.5], opacities: [1, 1, 0], discrete: true)
    }

    func space(at point: CGPoint, ctx: FXContext) {
        for side in [-1.0, 1.0] {
            for i in 0..<3 {
                let layer = block(5, color(Int(side > 0 ? 1 : 0) + i))
                add(layer, to: ctx)
                let move = FX.steps("position", (0..<5).map { step in
                    NSValue(point: point.offset(side * (CGFloat(i) * 9 + CGFloat(step) * 10 + 8), 0))
                })
                let fade = FX.steps("opacity", [1, 1, 1, 0])
                let group = CAAnimationGroup()
                group.animations = [move, fade]
                group.duration = 0.3
                group.beginTime = ctx.base + Double(i) * 0.03
                group.fillMode = .forwards
                group.isRemovedOnCompletion = false
                layer.add(group, forKey: "ripple")
            }
        }
    }

    func milestone(_ combo: Int, at point: CGPoint, ctx: FXContext) {
        let tone = 3
        let sprite = renderPixel(String(localized: "\(combo) COMBO!"), color: color(tone), fontSize: 14)
        let hold: CFTimeInterval = 0.8
        let (node, top) = popWord(sprite, at: point, rise: 20, scale: 3.5, hold: hold, tilt: 0, ctx: ctx)
        let blink = FX.steps("opacity", [1, 0.4, 1, 0.4, 1, 0])
        blink.duration = 0.3
        blink.beginTime = ctx.base + hold - 0.3
        blink.fillMode = .forwards
        blink.isRemovedOnCompletion = false
        node.glyph.add(blink, forKey: "vanish")
        var late = ctx
        late.delay = hold
        radialBlocks(at: top, count: 12, size: 7, speed: 420, color: color(tone).mixed(with: .white, 0.4), ctx: late, duration: 0.3)
        for i in 0..<ctx.count(6) {
            let tw = FX.spriteLayer(twinkle(i % palette.count), scale: 3)
            add(tw, to: ctx)
            FX.bloom(tw, at: top.offset(FX.rand(-90...90), FX.rand(-24...30)), base: ctx.base,
                     delay: Double(i) * 0.08, duration: 0.3, scales: [0.6, 1.2, 0.6], opacities: [1, 1, 0], discrete: true)
        }
    }

    func embers(from: CGPoint, to: CGPoint, ctx: FXContext) {
        for i in 0..<4 {
            let layer = block(FX.rand(4...6).rounded(), color(4 + i % 3))
            add(layer, to: ctx)
            let t = CGFloat(i) / 4
            let p = CGPoint(x: from.x + (to.x - from.x) * t + FX.rand(-12...12), y: from.y + (to.y - from.y) * t)
            FX.fly(layer, FX.Flight(
                from: p, velocity: CGVector(dx: FX.rand(-20...20), dy: FX.rand(70...130)), gravity: 0,
                duration: 0.5, delay: Double(i) * 0.04, scales: [1, 1], blinkOut: true
            ), base: ctx.base)
        }
    }
}
