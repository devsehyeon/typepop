import Foundation

/// 메뉴 막대에 띄울 키 수. 줄여서 쓰면 여섯 글자를 넘지 않는다 (한국어는 1억 타 전까지).
public enum CountFormat {
    /// 한국어: 1,234 / 1.2만 / 12만 / 1,234만 / 1.2억
    /// 영어: 1,234 / 12.3K / 123K / 1.2M / 123M / 1.2B
    public static func compact(_ n: Int, korean: Bool = true) -> String {
        let n = max(0, n)
        if n < 10_000 { return full(n) }
        if korean {
            if n < 100_000 { return trimmed(Double(n) / 10_000) + "만" }
            if n < 100_000_000 { return full(n / 10_000) + "만" }
            return trimmed(Double(n) / 100_000_000) + "억"
        }
        if n < 100_000 { return trimmed(Double(n) / 1_000) + "K" }
        if n < 1_000_000 { return full(n / 1_000) + "K" }
        if n < 100_000_000 { return trimmed(Double(n) / 1_000_000) + "M" }
        if n < 1_000_000_000 { return full(n / 1_000_000) + "M" }
        return trimmed(Double(n) / 1_000_000_000) + "B"
    }

    /// 12,345
    public static func full(_ n: Int) -> String {
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.groupingSeparator = ","
        f.usesGroupingSeparator = true
        return f.string(from: NSNumber(value: max(0, n))) ?? "\(n)"
    }

    /// 소수 첫째 자리까지, 반올림하지 않고 버린다 (99,999가 "10.0만"이 되지 않게). ".0"은 뺀다.
    private static func trimmed(_ value: Double) -> String {
        let tenth = (value * 10).rounded(.down) / 10
        if tenth == tenth.rounded(.down) { return String(Int(tenth)) }
        return String(format: "%.1f", tenth)
    }
}
