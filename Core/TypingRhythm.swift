import Foundation

/// 타자 속도로 콤보와 열기(heat)를 계산한다.
///
/// - 콤보: 키 사이 간격이 `comboGap`보다 짧으면 이어지고, 길면 1부터 다시 센다.
/// - 열기: 최근 `window`초 동안 친 키 수로 구한 초당 타수를 0...1로 바꾼 값.
///   빠르게 칠수록 색이 달아오르고 효과가 커진다.
public struct TypingRhythm: Sendable {
    public struct Tuning: Sendable {
        public var comboGap: TimeInterval = 0.9
        public var window: TimeInterval = 1.5
        /// 이 타수(초당)부터 달아오르기 시작한다.
        public var coolRate: Double = 2.5
        /// 이 타수(초당)에서 최고로 달아오른다.
        public var hotRate: Double = 10
        /// 콤보 배지를 띄우는 숫자. 마지막 값 뒤로는 `milestoneEvery`마다 띄운다.
        public var milestones: [Int] = [30, 60, 100]
        public var milestoneEvery: Int = 100

        public init() {}
    }

    public struct Hit: Equatable, Sendable {
        public var combo: Int
        public var heat: Double
        /// 이번 키로 도달한 콤보 배지 숫자.
        public var milestone: Int?
    }

    public var tuning: Tuning
    public private(set) var combo = 0
    private var lastHit: TimeInterval?
    private var recent: [TimeInterval] = []

    public init(tuning: Tuning = Tuning()) {
        self.tuning = tuning
    }

    public mutating func hit(at time: TimeInterval) -> Hit {
        if let last = lastHit, time - last <= tuning.comboGap {
            combo += 1
        } else {
            combo = 1
        }
        lastHit = time
        recent.append(time)
        recent.removeAll { time - $0 > tuning.window }
        return Hit(combo: combo, heat: heat(at: time), milestone: milestone(for: combo))
    }

    /// 쉬고 있으면 열기가 식는다.
    public func heat(at time: TimeInterval) -> Double {
        let count = recent.filter { time - $0 <= tuning.window }.count
        guard count > 1 else { return 0 }
        let rate = Double(count) / tuning.window
        let t = (rate - tuning.coolRate) / (tuning.hotRate - tuning.coolRate)
        let clamped = min(max(t, 0), 1)
        return clamped * clamped * (3 - 2 * clamped) // smoothstep
    }

    public mutating func breakCombo() {
        combo = 0
        lastHit = nil
        recent.removeAll()
    }

    func milestone(for combo: Int) -> Int? {
        if tuning.milestones.contains(combo) { return combo }
        if let last = tuning.milestones.last, combo > last, combo % tuning.milestoneEvery == 0 {
            return combo
        }
        return nil
    }
}
