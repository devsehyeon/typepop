import AppKit
import QuartzCore

/// 커서 자리. 좌표는 코코아 전역 좌표(주 화면 왼쪽 아래가 원점, 위로 갈수록 y 증가).
struct CaretAnchor {
    /// 커서 세로 막대의 사각형 (폭은 0에 가깝다).
    var rect: CGRect
    /// 커서를 못 찾아서 화면 아래 가운데에 대신 띄우는 중인지.
    var isFallback: Bool

    var lineHeight: CGFloat { max(12, min(rect.height, 60)) }
    /// 글자가 튀어나오는 점: 커서 막대의 위쪽 1/3 지점.
    var origin: CGPoint { CGPoint(x: rect.midX, y: rect.maxY - lineHeight * 0.3) }
}

/// 효과 하나를 그릴 때 스타일에 넘기는 정보.
struct FXContext {
    let container: CALayer
    let base: CFTimeInterval
    /// 이 시간(초) 뒤에 시작한다.
    var delay: CFTimeInterval = 0
    let heat: CGFloat
    let intensity: CGFloat

    /// 조각 개수 배율. 세기와 열기에 따라 늘어난다.
    var amount: CGFloat { intensity * (1 + heat * 0.9) }

    func count(_ n: CGFloat) -> Int { max(1, Int((n * amount).rounded())) }
}

enum PopStyleID: String, CaseIterable, Identifiable {
    case sticker, neon, pixel, terminal, glass, gold
    var id: String { rawValue }

    var title: String {
        switch self {
        case .sticker: return String(localized: "Sticker")
        case .neon: return String(localized: "Neon")
        case .pixel: return String(localized: "Pixel")
        case .terminal: return String(localized: "Terminal")
        case .glass: return String(localized: "Glass")
        case .gold: return String(localized: "Gold")
        }
    }

    /// 설정 창에서 묶어 보여 주는 갈래: 팡팡 터지는 것과 차분하고 세련된 것.
    var isCalm: Bool { [.terminal, .glass, .gold].contains(self) }

    /// 스타일 기본 글꼴 (PostScript 이름). 글래스는 시스템 둥근 글꼴이라 비워 둔다.
    var defaultFont: String {
        switch self {
        case .sticker: return "BMJUAOTF"
        case .neon: return "BMDoHyeon-OTF"
        case .pixel: return "AppleSDGothicNeo-ExtraBold"
        case .terminal: return "D2CodingBold"
        case .glass: return ""
        case .gold: return "NanumMyeongjoExtraBold"
        }
    }

    /// 스타일 고르기 버튼에 그릴 "팡"의 색 단계.
    var thumbnailTone: Int {
        switch self {
        case .pixel: return 3
        case .terminal: return 1
        case .gold: return 2
        case .glass: return 3
        default: return 4
        }
    }
}

/// 글자가 나타나는 모양.
enum GlyphEntrance {
    /// 작게 튀어나와 통통 튄다 (스티커·네온·픽셀)
    case bouncy
    /// 말랑하게 살짝 넘쳤다가 자리 잡는다 (글래스)
    case spring
    /// 부드럽게 떠오르며 또렷해진다 (골드)
    case glide
    /// 깜빡이며 그 자리에 바로 찍힌다 (터미널)
    case snap

    /// 한글 조합 중 자모가 바뀔 때 글자가 움찔하는 크기
    var pulse: [CGFloat]? {
        switch self {
        case .bouncy: return [1.32, 0.92, 1.04, 1.0]
        case .spring: return [1.14, 0.97, 1.01, 1.0]
        case .glide: return [1.06, 1.0]
        case .snap: return nil
        }
    }

    /// 조합 중 둥실거리는 높이와 한 번 오르는 시간
    var bob: (height: CGFloat, duration: CFTimeInterval)? {
        switch self {
        case .bouncy, .spring: return (5, 0.7)
        case .glide: return (3, 1.2)
        case .snap: return nil
        }
    }
}

/// 터지는 효과의 아트 디렉션. 글자 그림, 색, 터지는 모양을 정한다.
@MainActor
protocol PopStyle: AnyObject {
    var id: PopStyleID { get }
    /// 글자가 커서에서 튀어 오르는 높이 (pt).
    var riseHeight: CGFloat { get }
    /// 기울어진 채로 튀어 오르는지 (픽셀은 반듯하게).
    var tilts: Bool { get }

    func toneIndex(heat: CGFloat) -> Int
    func glyph(_ text: String, tone: Int) -> Sprite
    /// 스프라이트 기준 크기에 곱할 배율.
    func glyphScale(heat: CGFloat) -> CGFloat

    func burst(glyph: CALayer, sprite: Sprite, tone: Int, at center: CGPoint, scale: CGFloat, ctx: FXContext)
    func composeTick(glyph: CALayer, at center: CGPoint, tone: Int, ctx: FXContext)
    func enter(at point: CGPoint, ctx: FXContext)
    func backspace(at point: CGPoint, ctx: FXContext)
    func space(at point: CGPoint, ctx: FXContext)
    func milestone(_ combo: Int, at point: CGPoint, ctx: FXContext)
    /// 달아오른 상태에서 글자 뒤로 피어오르는 불씨.
    func embers(from: CGPoint, to: CGPoint, ctx: FXContext)
    func clearCaches()
    /// 글자가 나타나는 모양. 정하지 않으면 통통 튄다.
    var entrance: GlyphEntrance { get }
}

extension PopStyle {
    var entrance: GlyphEntrance { .bouncy }
}

/// 효과를 화면에 띄우는 곳. 스타일이 정한 모양을 커서 자리에 맞춰 배치하고, 끝나면 치운다.
@MainActor
final class PopEngine {
    struct Timing {
        /// 튀어 올라 자리 잡는 시간
        var rise: CFTimeInterval = 0.2
        /// 글자가 떠 있다가 터지기까지 (튀어 오르는 시간 포함)
        var hold: CFTimeInterval = 0.36
        /// 떠 있는 동안 위로 더 떠오르는 거리
        var drift: CGFloat = 7
        /// 지운 글자가 커서 위에 머무는 시간 (그다음 0.26초 동안 빨려 든다)
        var rewindHold: CFTimeInterval = 0.2
    }

    let overlay: OverlayController
    var style: PopStyle
    /// 효과 단계. 글자만 모드는 lettersOnly로 따로 켠다.
    enum Punch: Int {
        case soft, normal, hot

        /// 조각 개수 배율
        var amount: CGFloat { [0.35, 1.0, 1.6][rawValue] }
        /// 글자 크기 배율 (글자 크기 설정과 곱해진다)
        var glyph: CGFloat { [0.92, 1.0, 1.08][rawValue] }
        /// 은은하게는 빨리 쳐도 차분한 색을 유지하고, 화끈하게는 처음부터 달아오른 채로 시작한다.
        func heat(_ h: CGFloat) -> CGFloat {
            switch self {
            case .soft: return h * 0.3
            case .normal: return h
            case .hot: return 0.5 + 0.5 * h
            }
        }
        var motion: FX.Tuning {
            switch self {
            case .soft: return FX.Tuning(speed: 0.6, life: 0.8, bloom: 0.68)
            case .normal: return FX.Tuning()
            case .hot: return FX.Tuning(speed: 1.32, life: 1.18, bloom: 1.3)
            }
        }
    }

    var punch: Punch = .normal {
        didSet { applyMotion() }
    }
    /// 설정의 세부 조정: 조각 양, 퍼지는 거리, 튀어 오르는 높이 (모두 1이 기본)
    var amountScale: CGFloat = 1
    var spreadScale: CGFloat = 1 {
        didSet { applyMotion() }
    }
    var riseScale: CGFloat = 1
    /// 빠르게 칠수록 달아오르기 (끄면 늘 처음 색과 크기)
    var heatEnabled = true
    /// 키별 효과
    var enterEnabled = true
    var backspaceEnabled = true
    var spaceEnabled = true

    private func applyMotion() {
        var motion = punch.motion
        motion.speed *= spreadScale
        FX.tuning = motion
    }

    /// 조각 개수 배율 (FXContext.amount의 바탕)
    var intensity: CGFloat { punch.amount * amountScale }
    func tuned(_ heat: CGFloat) -> CGFloat { punch.heat(heatEnabled ? heat : 0) }
    /// 커서 위로 튀어 오르는 높이 (설정 배율 포함)
    var riseHeight: CGFloat { style.riseHeight * riseScale }
    /// 제자리 글자가 기준선에서 떠오르는 높이 (글자 크기 배율 포함). 글자 한가운데 = 기준선 + 이 값.
    var glyphLift: CGFloat { riseHeight * sizeIntensity * sizeScale }
    var timing = Timing()
    /// 효과 없이 글자만 띄운다 (메뉴의 효과: 글자만). 엔터·스페이스는 아무것도 띄우지 않는다.
    var lettersOnly = false
    /// 콤보 배지(30 콤보! 같은)를 띄울지. 글자만 모드에서는 이 값과 상관없이 띄우지 않는다.
    var showsCombo = true
    /// 글자 크기 배율. 글자와 터지는 조각을 모두 그 자리 기준으로 줄이고 키운다.
    var sizeScale: CGFloat = 1
    /// 친 글자 뒤에 까는 받침 (nil이면 없음). 글자가 화면에 묻혀 잘 안 보일 때 쓴다.
    var plate: GlyphPlate?
    private var lastBackspace: CFTimeInterval = 0

    init(overlay: OverlayController, style: PopStyle) {
        self.overlay = overlay
        self.style = style
    }

    // MARK: 글자

    func popLetter(_ text: String, anchor: CaretAnchor, heat: CGFloat) {
        let heat = tuned(heat)
        guard let (host, origin) = overlay.locate(anchor.origin) else { return }
        let container = makeContainer(in: host, around: origin)
        let base = FX.now()
        let tone = style.toneIndex(heat: heat)
        let sprite = style.glyph(text, tone: tone)
        let scale = style.glyphScale(heat: heat) * glyphIntensity
        let node = GlyphNode(sprite: sprite, scale: scale, tilt: style.tilts ? FX.rand(-0.16...0.16) * (1 + heat) : 0,
                             plate: plate)
        container.addSublayer(node.holder)

        let rise = (riseHeight + heat * 16 * riseScale) * sizeIntensity
        let to = origin.offset(FX.rand(-7...7), rise)
        let top = to.offset(0, timing.drift)
        node.popIn(from: origin, to: to, drift: timing.drift, rise: timing.rise, hold: timing.hold, base: base,
                   entrance: style.entrance)

        if lettersOnly {
            fadeOut(node.glyph, at: base + timing.hold)
            scheduleRemoval(container, after: timing.hold + 0.5)
            return
        }
        var ctx = FXContext(container: container, base: base, heat: heat, intensity: intensity)
        if heat > 0.55 {
            style.embers(from: origin, to: top, ctx: ctx)
        }
        ctx.delay = timing.hold
        style.burst(glyph: node.glyph, sprite: sprite, tone: tone, at: top, scale: scale, ctx: ctx)
        scheduleRemoval(container, after: timing.hold + 1.6)
    }

    // MARK: 한글 조합

    /// inPlace: 고정 위치용. 아래에서 튀어 오르지 않고 그 자리에서 톡 커지며 나타난다.
    func beginComposing(_ text: String, anchor: CaretAnchor, heat: CGFloat, inPlace: Bool = false) -> ComposingGlyph? {
        let heat = tuned(heat)
        guard let (host, origin) = overlay.locate(anchor.origin) else { return nil }
        let container = makeContainer(in: host, around: origin)
        let rise = (riseHeight + heat * 16 * riseScale) * sizeIntensity
        let to = origin.offset(inPlace ? 0 : FX.rand(-5...5), inPlace ? riseHeight * sizeIntensity : rise)
        let glyph = ComposingGlyph(
            engine: self, container: container, origin: inPlace ? to : origin,
            to: to, heat: heat
        )
        glyph.appear(text)
        return glyph
    }

    // MARK: 특수 키

    func enter(anchor: CaretAnchor, heat: CGFloat) {
        let heat = tuned(heat)
        guard !lettersOnly, enterEnabled, let (host, origin) = overlay.locate(anchor.origin) else { return }
        let container = makeContainer(in: host, around: origin)
        let ctx = FXContext(container: container, base: FX.now(), heat: heat, intensity: intensity)
        style.enter(at: origin, ctx: ctx)
        scheduleRemoval(container, after: 2.2)
    }

    /// 지우기. removed가 있으면 방금 지운 글자가 커서 위에 다시 나타났다가 커서로 빨려 들어간다.
    func backspace(anchor: CaretAnchor, heat: CGFloat, removed: String? = nil) {
        let heat = tuned(heat)
        guard backspaceEnabled else { return }
        // 지우기를 꾹 누르고 있으면 너무 많이 쌓이지 않게 간격을 둔다.
        let now = FX.now()
        let gap = now - lastBackspace
        guard gap > 0.06 else { return }
        lastBackspace = now
        // 꾹 눌러 연달아 지울 때는 머무는 시간을 줄여 되감기처럼 빠르게 지나간다.
        let hold = gap < 0.18 ? timing.rewindHold * 0.4 : timing.rewindHold
        guard let (host, origin) = overlay.locate(anchor.origin) else { return }
        let hasGlyph = removed.map { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty } ?? false
        if lettersOnly && !hasGlyph { return }
        let container = makeContainer(in: host, around: origin)
        guard let removed, hasGlyph else {
            style.backspace(at: origin, ctx: FXContext(container: container, base: now, heat: heat, intensity: intensity))
            scheduleRemoval(container, after: 1.0)
            return
        }
        // 1) 지운 글자가 커서 위에 또렷이 다시 떠서 잠깐 머문다.
        // 2) 머무는 시간이 끝나면 스타일의 빨아들이는 효과와 함께 커서 속으로 사라진다.
        let tone = style.toneIndex(heat: heat)
        let sprite = style.glyph(removed, tone: tone)
        let scale = style.glyphScale(heat: heat) * glyphIntensity
        let node = GlyphNode(sprite: sprite, scale: scale, tilt: 0, plate: plate)
        container.addSublayer(node.holder)
        let start = origin.offset(FX.rand(-3...3), riseHeight * sizeIntensity)
        node.suck(from: start, into: origin, spin: style.tilts ? (Bool.random() ? 2.8 : -2.8) : 0,
                  hold: hold, base: now)

        if lettersOnly {
            scheduleRemoval(container, after: hold + 0.4)
            return
        }
        // 스타일 효과는 머무는 시간이 끝날 때 시작한다. 그 전에는 보이지 않게 따로 담아 둔다.
        let later = CALayer()
        later.actions = FX.noActions
        later.frame = container.bounds
        later.opacity = 0
        container.insertSublayer(later, at: 0)
        let show = FX.steps("opacity", [0, 1], times: [0, 0])
        show.duration = 0.01
        show.beginTime = now + hold
        show.fillMode = .forwards
        show.isRemovedOnCompletion = false
        later.add(show, forKey: "show")
        style.backspace(at: origin, ctx: FXContext(container: later, base: now + hold, heat: heat, intensity: intensity))
        scheduleRemoval(container, after: 1.3)
    }

    func space(anchor: CaretAnchor, heat: CGFloat) {
        let heat = tuned(heat)
        guard !lettersOnly, spaceEnabled, let (host, _) = overlay.locate(anchor.origin) else { return }
        let local = overlay.localPoint(CGPoint(x: anchor.rect.midX, y: anchor.rect.minY + anchor.lineHeight * 0.15))
        let container = makeContainer(in: host, around: local)
        let ctx = FXContext(container: container, base: FX.now(), heat: heat, intensity: intensity)
        style.space(at: local, ctx: ctx)
        scheduleRemoval(container, after: 1.2)
    }

    func milestone(_ combo: Int, anchor: CaretAnchor, heat: CGFloat) {
        let heat = tuned(heat)
        guard showsCombo, !lettersOnly, let (host, origin) = overlay.locate(anchor.origin) else { return }
        let container = makeContainer(in: host, around: origin)
        let ctx = FXContext(container: container, base: FX.now(), heat: heat, intensity: intensity)
        style.milestone(combo, at: origin.offset(0, riseHeight * 2.4 * sizeIntensity), ctx: ctx)
        scheduleRemoval(container, after: 2.2)
    }

    /// 메뉴에서 스타일을 고르면 그 자리 아래에서 "팡!"을 한 번 보여 준다.
    func preview(at point: CGPoint) {
        let anchor = CaretAnchor(rect: CGRect(x: point.x, y: point.y, width: 0, height: 20), isFallback: false)
        if lettersOnly {
            popLetter(AppLanguage.sampleLetter, anchor: anchor, heat: 0.6)
        } else {
            enter(anchor: anchor, heat: 0.6)
        }
    }

    /// '직접' 자리를 옮길 때: 그 자리에 실제로 칠 때처럼 "팡"이 떴다가 터진다. center는 글자 한가운데.
    func previewInPlace(center: CGPoint) {
        let base = CGPoint(x: center.x, y: center.y - glyphLift)
        let anchor = CaretAnchor(rect: CGRect(x: base.x, y: base.y, width: 0, height: 20), isFallback: true)
        let letter = AppLanguage.sampleLetter
        guard let glyph = beginComposing(letter, anchor: anchor, heat: 0.6, inPlace: true) else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + timing.hold) { glyph.commit(letter, heat: 0.6) }
    }

    /// 글자만 모드: 터지지 않고 살짝 커지며 사라진다.
    func fadeOut(_ glyph: CALayer, at begin: CFTimeInterval) {
        let scale = CABasicAnimation(keyPath: "transform.scale")
        scale.fromValue = 1
        scale.toValue = 1.14
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 1
        fade.toValue = 0
        let group = CAAnimationGroup()
        group.animations = [scale, fade]
        group.duration = 0.22
        group.beginTime = begin
        group.timingFunction = CAMediaTimingFunction(name: .easeOut)
        group.fillMode = .forwards
        group.isRemovedOnCompletion = false
        glyph.add(group, forKey: "fadeOut")
    }

    func clearAll() {
        overlay.clearEffects()
        style.clearCaches()
    }

    // MARK: 내부

    /// 세기 설정이 글자 크기에 주는 영향 (조각 개수보다 덜 바뀌게).
    var sizeIntensity: CGFloat { punch.glyph }
    var glyphIntensity: CGFloat { punch.glyph }

    /// 효과 하나를 담는 층. 글자 크기 배율은 origin을 중심으로 이 층 전체에 건다.
    func makeContainer(in host: CALayer, around origin: CGPoint) -> CALayer {
        // 효과가 너무 많이 쌓이면 가장 오래된 것부터 치운다.
        if let subs = host.sublayers, subs.count > 90 {
            subs.prefix(subs.count - 90).forEach { $0.removeFromSuperlayer() }
        }
        let container = CALayer()
        container.actions = FX.noActions
        container.anchorPoint = .zero
        container.bounds = host.bounds
        container.position = .zero
        container.masksToBounds = false
        if sizeScale != 1 {
            var t = CATransform3DMakeTranslation(origin.x, origin.y, 0)
            t = CATransform3DScale(t, sizeScale, sizeScale, 1)
            t = CATransform3DTranslate(t, -origin.x, -origin.y, 0)
            container.sublayerTransform = t
        }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        host.addSublayer(container)
        CATransaction.commit()
        return container
    }

    func scheduleRemoval(_ layer: CALayer, after seconds: CFTimeInterval) {
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds) { [weak layer] in
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            layer?.removeFromSuperlayer()
            CATransaction.commit()
        }
    }
}

// MARK: - 글자 노드

/// 친 글자 뒤에 까는 반투명 받침. 글자가 배경에 묻혀 잘 안 보일 때 설정에서 켠다.
struct GlyphPlate: Equatable {
    enum Tone: String, CaseIterable {
        case dark, light
    }
    var tone: Tone
    /// 받침의 진하기 (0.2 ~ 1)
    var opacity: CGFloat
}

/// 글자 하나: 위치와 기울기를 맡는 holder 안에 크기·투명도를 맡는 glyph 층이 들어 있다.
/// glyph 층 안에는 아래부터 받침(켰을 때)과 글자 그림이 겹쳐 있어서, glyph에 거는 커지기·흐려지기·
/// 터지며 사라지기 같은 움직임을 받침도 똑같이 따라간다.
@MainActor
final class GlyphNode {
    let holder = CALayer()
    let glyph = CALayer()
    private let art: CALayer
    private let plateLayer: CALayer?
    private(set) var sprite: Sprite
    private(set) var scale: CGFloat

    init(sprite: Sprite, scale: CGFloat, tilt: CGFloat, plate: GlyphPlate? = nil) {
        self.sprite = sprite
        self.scale = scale
        art = FX.spriteLayer(sprite, scale: scale, hiddenUntilAnimated: false)
        plateLayer = plate.map(Self.makePlate)
        holder.actions = FX.noActions
        holder.bounds = .zero
        holder.transform = CATransform3DMakeRotation(tilt, 0, 0, 1)
        glyph.actions = FX.noActions
        if let plateLayer { glyph.addSublayer(plateLayer) }
        glyph.addSublayer(art)
        layout()
        holder.addSublayer(glyph)
        glyph.position = .zero
    }

    func replace(with sprite: Sprite, scale: CGFloat) {
        self.sprite = sprite
        self.scale = scale
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        art.contents = sprite.image
        art.magnificationFilter = sprite.pixelated ? .nearest : .linear
        layout()
        CATransaction.commit()
    }

    /// 글자 그림 크기에 맞춰 glyph 층, 글자 그림, 받침의 크기와 자리를 정한다.
    private func layout() {
        let size = CGSize(width: sprite.size.width * scale, height: sprite.size.height * scale)
        glyph.bounds = CGRect(origin: .zero, size: size)
        art.bounds = glyph.bounds
        art.position = CGPoint(x: size.width / 2, y: size.height / 2)
        guard let plateLayer else { return }
        // 받침은 빛 번짐·외곽선 여백을 뺀 글자 몸통을 감싼다. 좁은 글자(i, l)도 납작한 막대가 되지 않게 최소 폭을 둔다.
        let body = sprite.body == .zero ? sprite.size : sprite.body
        let bodySize = CGSize(width: body.width * scale, height: body.height * scale)
        let pad = max(6, bodySize.height * 0.24)
        let height = bodySize.height + pad * 2
        let width = max(bodySize.width + pad * 2, height * 0.86)
        plateLayer.bounds = CGRect(x: 0, y: 0, width: width, height: height)
        plateLayer.position = art.position
        plateLayer.cornerRadius = min(width, height) * 0.3
        plateLayer.shadowPath = CGPath(roundedRect: plateLayer.bounds, cornerWidth: plateLayer.cornerRadius,
                                       cornerHeight: plateLayer.cornerRadius, transform: nil)
    }

    private static func makePlate(_ plate: GlyphPlate) -> CALayer {
        let layer = CALayer()
        layer.actions = FX.noActions
        layer.cornerCurve = .continuous
        let strength = max(0.2, min(1, plate.opacity))
        switch plate.tone {
        case .dark:
            layer.backgroundColor = CGColor(gray: 0.06, alpha: strength)
            layer.borderColor = CGColor(gray: 1, alpha: 0.1 * strength)
            layer.shadowOpacity = Float(0.3 * strength)
        case .light:
            layer.backgroundColor = CGColor(gray: 1, alpha: min(1, strength * 1.25))
            layer.borderColor = CGColor(gray: 0, alpha: 0.08 * strength)
            layer.shadowOpacity = Float(0.22 * strength)
        }
        layer.borderWidth = 1
        layer.shadowColor = CGColor(gray: 0, alpha: 1)
        layer.shadowRadius = 8
        layer.shadowOffset = CGSize(width: 0, height: -2)
        return layer
    }

    /// 지운 글자: 커서 위에 툭 나타났다가 빙글 돌며 커서 속으로 빨려 들어간다.
    func suck(from start: CGPoint, into target: CGPoint, spin: CGFloat, hold: CFTimeInterval, base: CFTimeInterval) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        holder.position = target
        glyph.opacity = 0
        CATransaction.commit()
        let pull: CFTimeInterval = 0.26
        let duration = hold + pull
        let h = NSNumber(value: hold / duration)
        let appear = NSNumber(value: min(0.09, hold * 0.5) / duration)
        let move = CAKeyframeAnimation(keyPath: "position")
        move.values = [start.offset(0, -10), start, start.offset(0, 5), target]
        move.keyTimes = [0, appear, h, 1]
        move.timingFunctions = [FX.easeOutQuint, CAMediaTimingFunction(name: .easeInEaseOut), FX.easeInQuad]
        let rot = CAKeyframeAnimation(keyPath: "transform.rotation.z")
        rot.values = [0, 0, spin]
        rot.keyTimes = [0, h, 1]
        rot.timingFunctions = [CAMediaTimingFunction(name: .linear), FX.easeInQuad]
        let holderGroup = CAAnimationGroup()
        holderGroup.animations = [move, rot]
        holderGroup.duration = duration
        holderGroup.beginTime = base
        holderGroup.fillMode = .forwards
        holderGroup.isRemovedOnCompletion = false
        holder.add(holderGroup, forKey: "suck")

        let scale = CAKeyframeAnimation(keyPath: "transform.scale")
        // 머무는 동안 살짝 부풀었다가(지워질 각오), 빨려 들며 납작하게 줄어든다.
        scale.values = [0.4, 1.12, 1.0, 1.06, 0.05]
        scale.keyTimes = [0, appear, NSNumber(value: h.doubleValue * 0.7), h, 1]
        scale.timingFunctions = [FX.easeOutQuint, CAMediaTimingFunction(name: .easeOut),
                                 CAMediaTimingFunction(name: .easeIn), FX.easeInQuad]
        let fade = CAKeyframeAnimation(keyPath: "opacity")
        fade.values = [0, 1, 1, 0]
        fade.keyTimes = [0, NSNumber(value: appear.doubleValue * 0.5), 0.9, 1]
        let glyphGroup = CAAnimationGroup()
        glyphGroup.animations = [scale, fade]
        glyphGroup.duration = duration
        glyphGroup.beginTime = base
        glyphGroup.fillMode = .forwards
        glyphGroup.isRemovedOnCompletion = false
        glyph.add(glyphGroup, forKey: "suck")
    }

    /// 커서에서 나와 자리 잡고, 터질 때까지 조금씩 떠오른다. 나오는 모양은 스타일이 정한다.
    func popIn(from: CGPoint, to: CGPoint, drift: CGFloat, rise: CFTimeInterval, hold: CFTimeInterval, base: CFTimeInterval,
               entrance: GlyphEntrance = .bouncy) {
        let top = to.offset(0, drift)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        holder.position = top
        CATransaction.commit()

        let move = CAKeyframeAnimation(keyPath: "position")
        let riseEnd = NSNumber(value: min(1, rise / max(hold, 0.001)))
        switch entrance {
        case .snap:
            // 아래에서 올라오지 않고 그 자리에 바로 찍힌다.
            move.values = [to, top]
            move.keyTimes = [0, 1]
        case .glide:
            // 커서 가까이에서 시작해 미끄러지듯 떠오른다.
            move.values = [CGPoint(x: to.x, y: from.y + (to.y - from.y) * 0.45), to, top]
            move.keyTimes = [0, riseEnd, 1]
            move.timingFunctions = [CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1), CAMediaTimingFunction(name: .easeOut)]
        case .bouncy, .spring:
            move.values = [from, to, top]
            move.keyTimes = [0, riseEnd, 1]
            move.timingFunctions = [FX.easeOutQuint, CAMediaTimingFunction(name: .easeOut)]
        }
        move.duration = hold
        move.beginTime = base
        holder.add(move, forKey: "rise")

        var animations: [CAAnimation] = []
        var duration = rise * 1.6
        switch entrance {
        case .bouncy:
            let pop = CAKeyframeAnimation(keyPath: "transform.scale")
            pop.values = [0.18, 1.24, 0.9, 1.05, 1.0]
            pop.keyTimes = [0, 0.38, 0.62, 0.82, 1]
            animations = [pop]
        case .spring:
            let pop = CAKeyframeAnimation(keyPath: "transform.scale")
            pop.values = [0.55, 1.1, 0.97, 1.0]
            pop.keyTimes = [0, 0.42, 0.72, 1]
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0, 1, 1]
            fade.keyTimes = [0, 0.2, 1]
            animations = [pop, fade]
            duration = rise * 1.8
        case .glide:
            let grow = CAKeyframeAnimation(keyPath: "transform.scale")
            grow.values = [0.88, 1.0]
            grow.timingFunction = CAMediaTimingFunction(controlPoints: 0.16, 1, 0.3, 1)
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = [0, 1]
            fade.timingFunction = CAMediaTimingFunction(name: .easeOut)
            animations = [grow, fade]
            duration = rise * 1.5
        case .snap:
            // 형광 화면이 켜질 때처럼 짧게 깜빡인다.
            animations = [FX.steps("opacity", [1, 0.25, 1, 0.6, 1], times: [0, 0.3, 0.5, 0.7, 0.85])]
            duration = 0.12
        }
        let group = CAAnimationGroup()
        group.animations = animations
        group.duration = duration
        group.beginTime = base
        glyph.add(group, forKey: "pop")
    }
}

// MARK: - 조합 중인 한글

/// ㅎ → 하 → 한 처럼 바뀌는 글자. 같은 자리에 떠 있다가 글자가 완성되면 터진다.
@MainActor
final class ComposingGlyph {
    private unowned let engine: PopEngine
    private let container: CALayer
    private let origin: CGPoint
    private let to: CGPoint
    private var node: GlyphNode?
    private var tone: Int
    private var heat: CGFloat
    private(set) var isFinished = false
    private var idleWork: DispatchWorkItem?

    init(engine: PopEngine, container: CALayer, origin: CGPoint, to: CGPoint, heat: CGFloat) {
        self.engine = engine
        self.container = container
        self.origin = origin
        self.to = to
        self.heat = heat
        self.tone = engine.style.toneIndex(heat: heat)
    }

    private var scale: CGFloat { engine.style.glyphScale(heat: heat) * engine.glyphIntensity }

    func appear(_ text: String) {
        let sprite = engine.style.glyph(text, tone: tone)
        let tilt = engine.style.tilts ? FX.rand(-0.1...0.1) : 0
        let node = GlyphNode(sprite: sprite, scale: scale, tilt: tilt, plate: engine.plate)
        self.node = node
        container.addSublayer(node.holder)
        let base = FX.now()
        node.popIn(from: origin, to: to, drift: 0, rise: engine.timing.rise, hold: engine.timing.rise, base: base,
                   entrance: engine.style.entrance)
        bob(node, base: base + engine.timing.rise)
        armIdle()
    }

    /// 자모가 하나 더해지거나 빠졌다.
    func update(_ text: String, heat: CGFloat) {
        let heat = engine.tuned(heat)
        guard let node, !isFinished else { return }
        self.heat = max(self.heat, heat)
        node.replace(with: engine.style.glyph(text, tone: tone), scale: scale)
        let base = FX.now()
        if let values = engine.style.entrance.pulse {
            let pulse = CAKeyframeAnimation(keyPath: "transform.scale")
            pulse.values = values
            pulse.duration = values.count > 2 ? 0.2 : 0.16
            pulse.timingFunction = CAMediaTimingFunction(name: .easeOut)
            pulse.beginTime = base
            node.glyph.add(pulse, forKey: "pulse")
        } else {
            let flicker = FX.steps("opacity", [0.3, 1], times: [0, 0.5])
            flicker.duration = 0.06
            flicker.beginTime = base
            node.glyph.add(flicker, forKey: "pulse")
        }
        node.glyph.opacity = 1
        node.glyph.removeAnimation(forKey: "idleFade")
        if !engine.lettersOnly {
            let ctx = FXContext(container: container, base: base, heat: self.heat, intensity: engine.intensity)
            engine.style.composeTick(glyph: node.glyph, at: currentPosition, tone: tone, ctx: ctx)
        }
        armIdle()
    }

    /// 글자가 완성됐다. 마지막 모양으로 바꾸고 바로 터뜨린다.
    func commit(_ text: String, heat: CGFloat) {
        let heat = engine.tuned(heat)
        guard let node, !isFinished else { return }
        isFinished = true
        idleWork?.cancel()
        self.heat = max(self.heat, heat)
        let sprite = engine.style.glyph(text, tone: tone)
        node.replace(with: sprite, scale: scale)
        let center = freeze(node)
        node.glyph.opacity = 1
        node.glyph.removeAnimation(forKey: "idleFade")
        if engine.lettersOnly {
            engine.fadeOut(node.glyph, at: FX.now())
            engine.scheduleRemoval(container, after: 0.5)
            return
        }
        let ctx = FXContext(container: container, base: FX.now(), heat: self.heat, intensity: engine.intensity)
        engine.style.burst(glyph: node.glyph, sprite: sprite, tone: tone, at: center, scale: scale, ctx: ctx)
        engine.scheduleRemoval(container, after: 1.6)
    }

    /// 지우기로 조합 중이던 글자가 사라졌다: 커서로 빨려 들어간다.
    func cancel() {
        guard let node, !isFinished else { return }
        isFinished = true
        idleWork?.cancel()
        let center = freeze(node)
        let base = FX.now()
        let suck = CAAnimationGroup()
        let move = CABasicAnimation(keyPath: "position")
        move.fromValue = center
        move.toValue = origin
        let shrink = CABasicAnimation(keyPath: "transform.scale")
        shrink.toValue = 0.05
        let spin = CABasicAnimation(keyPath: "transform.rotation.z")
        spin.byValue = CGFloat.pi * (Bool.random() ? 1 : -1)
        suck.animations = [move, shrink, spin]
        suck.duration = 0.2
        suck.timingFunction = FX.easeInBack
        suck.beginTime = base
        suck.fillMode = .forwards
        suck.isRemovedOnCompletion = false
        node.holder.add(suck, forKey: "suck")
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.toValue = 0
        fade.beginTime = base + 0.12
        fade.duration = 0.08
        fade.fillMode = .forwards
        fade.isRemovedOnCompletion = false
        node.glyph.add(fade, forKey: "fade")
        if !engine.lettersOnly {
            let ctx = FXContext(container: container, base: base, heat: heat, intensity: engine.intensity)
            engine.style.backspace(at: origin, ctx: ctx)
        }
        engine.scheduleRemoval(container, after: 1.0)
    }

    /// 앱을 바꾸는 등 조합이 조용히 끝났다: 터뜨리지 않고 사라진다.
    func dismiss() {
        guard let node, !isFinished else { return }
        isFinished = true
        idleWork?.cancel()
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.toValue = 0
        fade.duration = 0.25
        fade.fillMode = .forwards
        fade.isRemovedOnCompletion = false
        node.glyph.add(fade, forKey: "fade")
        engine.scheduleRemoval(container, after: 0.4)
    }

    private var currentPosition: CGPoint {
        guard let node else { return to }
        return node.holder.presentation()?.position ?? node.holder.position
    }

    /// 둥실거리는 움직임을 멈추고 지금 자리에 고정한다.
    private func freeze(_ node: GlyphNode) -> CGPoint {
        let p = currentPosition
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        node.holder.removeAnimation(forKey: "bob")
        node.holder.removeAnimation(forKey: "rise")
        node.holder.position = p
        CATransaction.commit()
        return p
    }

    private func bob(_ node: GlyphNode, base: CFTimeInterval) {
        guard let motion = engine.style.entrance.bob else { return }
        let bob = CABasicAnimation(keyPath: "position.y")
        bob.fromValue = 0
        bob.toValue = motion.height
        bob.duration = motion.duration
        bob.autoreverses = true
        bob.repeatCount = .infinity
        bob.isAdditive = true
        bob.beginTime = base
        bob.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        node.holder.add(bob, forKey: "bob")
    }

    /// 조합하다 멈추면 3초 뒤 반쯤 흐려진다 (글자는 계속 조합 중).
    private func armIdle() {
        idleWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self, let node = self.node, !self.isFinished else { return }
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.toValue = 0.35
            fade.duration = 0.6
            fade.fillMode = .forwards
            fade.isRemovedOnCompletion = false
            node.glyph.add(fade, forKey: "idleFade")
        }
        idleWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 3, execute: work)
    }
}
