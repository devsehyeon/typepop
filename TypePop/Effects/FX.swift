import QuartzCore

/// 효과를 만드는 작은 도구 모음.
///
/// 모든 움직임은 Core Animation 애니메이션으로 미리 예약한다. 화면 그리기는 시스템의 렌더 서버가
/// 디스플레이 주사율(60·120Hz)로 처리하므로, 앱의 메인 스레드가 바빠도 끊기지 않는다.
enum FX {
    static func now() -> CFTimeInterval { CACurrentMediaTime() }

    /// 속성을 바꿀 때 Core Animation이 저절로 넣는 0.25초 전환을 끈다.
    /// (글자가 ㅎ → 하로 바뀔 때 두 그림이 겹쳐 보이지 않게)
    static let noActions: [String: CAAction] = [
        "contents": NSNull(), "bounds": NSNull(), "position": NSNull(), "transform": NSNull(),
        "opacity": NSNull(), "hidden": NSNull(), "contentsRect": NSNull(), "backgroundColor": NSNull(),
        "sublayers": NSNull(), "onOrderIn": NSNull(), "onOrderOut": NSNull(),
    ]

    /// 효과 단계(은은하게·보통·화끈하게)에 따라 모든 조각과 고리에 함께 거는 배율.
    struct Tuning {
        /// 조각이 날아가는 속도 (멀리 퍼지는 정도)
        var speed: CGFloat = 1
        /// 조각이 살아 있는 시간
        var life: CGFloat = 1
        /// 고리·별·글씨가 커지는 정도
        var bloom: CGFloat = 1
    }

    /// 효과는 메인 스레드에서만 만든다.
    nonisolated(unsafe) static var tuning = Tuning()

    static func rand(_ range: ClosedRange<CGFloat>) -> CGFloat { CGFloat.random(in: range) }
    static func randAngle() -> CGFloat { CGFloat.random(in: 0..<(2 * .pi)) }

    /// 그림 한 장짜리 레이어. 처음엔 투명하게 두고 애니메이션이 시작될 때 보인다.
    static func spriteLayer(_ sprite: Sprite, scale: CGFloat = 1, hiddenUntilAnimated: Bool = true) -> CALayer {
        let layer = CALayer()
        layer.actions = noActions
        layer.contents = sprite.image
        layer.bounds = CGRect(origin: .zero, size: CGSize(width: sprite.size.width * scale, height: sprite.size.height * scale))
        layer.contentsGravity = .resize
        if sprite.pixelated {
            layer.magnificationFilter = .nearest
            layer.minificationFilter = .nearest
        } else {
            layer.minificationFilter = .trilinear
        }
        if hiddenUntilAnimated { layer.opacity = 0 }
        return layer
    }

    static func solidLayer(size: CGSize, color: CGColor, corner: CGFloat = 0) -> CALayer {
        let layer = CALayer()
        layer.actions = noActions
        layer.bounds = CGRect(origin: .zero, size: size)
        layer.backgroundColor = color
        layer.cornerRadius = corner
        layer.opacity = 0
        return layer
    }

    /// 중력을 받으며 날아가는 조각. 등가속도 운동의 궤적은 2차 베지어 곡선과 똑같아서
    /// 경로 하나로 정확하게 그린다.
    struct Flight {
        var from: CGPoint
        var velocity: CGVector           // pt/s
        var gravity: CGFloat = -1000     // pt/s² (아래로)
        var duration: CFTimeInterval = 0.8
        var delay: CFTimeInterval = 0
        var spin: CGFloat = 0            // rad/s
        var startRotation: CGFloat = 0
        var scales: [CGFloat] = [1, 0.2]
        var opacities: [Float] = [1, 1, 0]
        var opacityTimes: [NSNumber] = [0, 0.6, 1]
        /// 공기 저항 느낌. 1이면 등속, 클수록 처음에 빠르고 금방 느려진다.
        var drag: CGFloat = 1
        /// 진행 방향으로 머리를 돌린다 (불꽃 줄기).
        var orientToVelocity = false
        /// 앞뒤로 뒤집히는 색종이처럼 가로 폭을 흔든다.
        var flipRate: CGFloat = 0
        /// 픽셀 아트처럼 끊어서 깜빡이며 사라진다.
        var blinkOut = false
    }

    static func fly(_ layer: CALayer, _ flight: Flight, base: CFTimeInterval) {
        var f = flight
        f.velocity = CGVector(dx: f.velocity.dx * tuning.speed, dy: f.velocity.dy * tuning.speed)
        f.duration *= CFTimeInterval(tuning.life)
        let T = CGFloat(f.duration)
        let end = CGPoint(
            x: f.from.x + f.velocity.dx * T,
            y: f.from.y + f.velocity.dy * T + 0.5 * f.gravity * T * T
        )
        let control = CGPoint(x: f.from.x + f.velocity.dx * T / 2, y: f.from.y + f.velocity.dy * T / 2)
        let path = CGMutablePath()
        path.move(to: f.from)
        path.addQuadCurve(to: end, control: control)

        layer.position = f.from
        var animations: [CAAnimation] = []

        let move = CAKeyframeAnimation(keyPath: "position")
        move.path = path
        if f.drag > 1 {
            // 처음에 빠르고 갈수록 느려진다.
            let k = min(0.9, 0.1 + 0.15 * f.drag)
            move.timingFunction = CAMediaTimingFunction(controlPoints: 0.1, Float(k), 0.4, 1)
        }
        if f.orientToVelocity { move.rotationMode = .rotateAuto }
        animations.append(move)

        if !f.orientToVelocity, f.spin != 0 || f.startRotation != 0 {
            let spin = CABasicAnimation(keyPath: "transform.rotation.z")
            spin.fromValue = f.startRotation
            spin.toValue = f.startRotation + f.spin * T
            animations.append(spin)
        }

        if f.scales.count >= 2 {
            let scale = CAKeyframeAnimation(keyPath: f.flipRate != 0 ? "transform.scale.y" : "transform.scale")
            scale.values = f.scales
            animations.append(scale)
            if f.flipRate != 0 {
                let flip = CAKeyframeAnimation(keyPath: "transform.scale.x")
                let steps = 12
                flip.values = (0...steps).map { i -> CGFloat in
                    let t = CGFloat(i) / CGFloat(steps)
                    let s = f.scales.first! + (f.scales.last! - f.scales.first!) * t
                    return s * cos(t * T * f.flipRate * 2 * .pi)
                }
                animations.append(flip)
            }
        }

        if f.blinkOut {
            animations.append(steps("opacity", [1, 0, 1, 0, 1, 0], times: [0, 0.62, 0.7, 0.78, 0.86, 0.94]))
        } else {
            let fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = f.opacities
            fade.keyTimes = f.opacityTimes
            animations.append(fade)
        }

        let group = CAAnimationGroup()
        group.animations = animations
        group.duration = f.duration
        group.beginTime = base + f.delay
        group.fillMode = .forwards
        group.isRemovedOnCompletion = false
        layer.add(group, forKey: "fly")
    }

    /// 제자리에서 커지며 사라지는 고리·별 같은 것.
    static func bloom(
        _ layer: CALayer, at point: CGPoint, base: CFTimeInterval, delay: CFTimeInterval = 0,
        duration: CFTimeInterval, scales: [CGFloat], opacities: [Float] = [1, 0],
        rotation: (from: CGFloat, to: CGFloat)? = nil, timing: CAMediaTimingFunction? = nil,
        discrete: Bool = false
    ) {
        let scales = scales.map { $0 * tuning.bloom }
        layer.position = point
        let scale: CAKeyframeAnimation
        let fade: CAKeyframeAnimation
        if discrete {
            scale = steps("transform.scale", scales)
            fade = steps("opacity", opacities)
        } else {
            scale = CAKeyframeAnimation(keyPath: "transform.scale")
            scale.values = scales
            fade = CAKeyframeAnimation(keyPath: "opacity")
            fade.values = opacities
        }
        var animations: [CAAnimation] = [scale, fade]
        if let r = rotation {
            let rot = CABasicAnimation(keyPath: "transform.rotation.z")
            rot.fromValue = r.from
            rot.toValue = r.to
            animations.append(rot)
        }
        let group = CAAnimationGroup()
        group.animations = animations
        group.duration = duration
        group.beginTime = base + delay
        group.fillMode = .forwards
        group.isRemovedOnCompletion = false
        group.timingFunction = timing ?? CAMediaTimingFunction(name: .easeOut)
        layer.add(group, forKey: "bloom")
    }

    /// 값이 뚝뚝 바뀌는 키프레임 (깜빡임, 옛날 게임 움직임).
    /// times는 각 값이 시작하는 시점(0...1)이다. Core Animation은 이 모드에서 keyTimes를
    /// 값보다 하나 더 요구해서, 끝(1)을 붙여 넣는다. 마지막 값은 애니메이션이 끝난 뒤에도 유지된다.
    static func steps(_ keyPath: String, _ values: [Any], times: [Double]? = nil) -> CAKeyframeAnimation {
        let animation = CAKeyframeAnimation(keyPath: keyPath)
        animation.values = values
        animation.calculationMode = .discrete
        let starts = times ?? (0..<values.count).map { Double($0) / Double(values.count) }
        animation.keyTimes = (starts + [1.0]).map { NSNumber(value: $0) }
        return animation
    }

    /// 애니메이션 여러 개를 한 묶음으로 예약한다. 끝난 뒤 마지막 모양을 유지한다.
    static func play(
        _ layer: CALayer, _ animations: [CAAnimation], base: CFTimeInterval, delay: CFTimeInterval = 0,
        duration: CFTimeInterval, timing: CAMediaTimingFunction? = nil, key: String = "play"
    ) {
        let group = CAAnimationGroup()
        group.animations = animations
        group.duration = duration
        group.beginTime = base + delay
        group.fillMode = .forwards
        group.isRemovedOnCompletion = false
        if let timing { group.timingFunction = timing }
        layer.add(group, forKey: key)
    }

    static func keyframes(_ keyPath: String, _ values: [Any], times: [Double]? = nil,
                          timing: CAMediaTimingFunction? = nil) -> CAKeyframeAnimation {
        let animation = CAKeyframeAnimation(keyPath: keyPath)
        animation.values = values
        if let times { animation.keyTimes = times.map { NSNumber(value: $0) } }
        if let timing { animation.timingFunction = timing }
        return animation
    }

    static let easeOutBack = CAMediaTimingFunction(controlPoints: 0.34, 1.56, 0.64, 1)
    static let easeOutQuint = CAMediaTimingFunction(controlPoints: 0.22, 1, 0.36, 1)
    static let easeInQuad = CAMediaTimingFunction(controlPoints: 0.55, 0.085, 0.68, 0.53)
    static let easeInBack = CAMediaTimingFunction(controlPoints: 0.6, -0.28, 0.735, 0.045)
}

extension CGVector {
    static func polar(_ angle: CGFloat, _ speed: CGFloat) -> CGVector {
        CGVector(dx: cos(angle) * speed, dy: sin(angle) * speed)
    }
}

extension CGPoint {
    func offset(_ dx: CGFloat, _ dy: CGFloat) -> CGPoint { CGPoint(x: x + dx, y: y + dy) }
}
