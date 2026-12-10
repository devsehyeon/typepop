import Foundation

/// 날짜별로 키를 몇 번 쳤는지만 센다. 어떤 키였는지, 어느 앱이었는지는 담지 않는다.
public struct TypingLog: Equatable, Sendable {
    /// "2026-12-09" → 3214
    public private(set) var counts: [String: Int]
    /// 이보다 오래된 날은 지운다.
    public var keepDays = 60

    public init(counts: [String: Int] = [:]) {
        self.counts = counts
    }

    public static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    public mutating func add(_ n: Int = 1, at date: Date, calendar: Calendar = .current) {
        counts[Self.dayKey(date, calendar: calendar), default: 0] += n
    }

    public func count(on date: Date, calendar: Calendar = .current) -> Int {
        counts[Self.dayKey(date, calendar: calendar)] ?? 0
    }

    /// 오늘을 끝으로 n일. 오래된 날부터, 안 친 날은 0.
    public func lastDays(_ n: Int, endingAt date: Date, calendar: Calendar = .current) -> [(day: Date, count: Int)] {
        let today = calendar.startOfDay(for: date)
        return (0..<n).reversed().compactMap { back in
            guard let day = calendar.date(byAdding: .day, value: -back, to: today) else { return nil }
            return (day, count(on: day, calendar: calendar))
        }
    }

    /// 가장 많이 친 날.
    public var best: (day: String, count: Int)? {
        counts.max { a, b in a.value < b.value || (a.value == b.value && a.key > b.key) }.map { ($0.key, $0.value) }
    }

    /// keepDays보다 오래된 날을 지운다.
    public mutating func prune(now: Date, calendar: Calendar = .current) {
        guard let cutoff = calendar.date(byAdding: .day, value: -(keepDays - 1), to: calendar.startOfDay(for: now)) else { return }
        let cutoffKey = Self.dayKey(cutoff, calendar: calendar)
        counts = counts.filter { $0.key >= cutoffKey }
    }
}
