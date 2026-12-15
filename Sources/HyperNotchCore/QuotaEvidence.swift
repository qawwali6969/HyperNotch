import Foundation

/// UI and reminder eligibility share a single rule: no observation means no value.
/// Connection probes, configured tokens and account balances are not quota windows.
public enum QuotaEvidence {
    public static func remaining(used: Double?, remaining: Double?) -> Double? {
        if let remaining { return validPercent(remaining) }
        if let used, let valid = validPercent(used) { return 100 - valid }
        return nil
    }

    private static func validPercent(_ value: Double) -> Double? {
        value.isFinite && (0...100).contains(value) ? value : nil
    }

    public static func earliestReset(_ dates: [Date], now: Date = Date()) -> Date? {
        dates.filter { $0 > now && $0.timeIntervalSince1970.isFinite }.min()
    }

    public static func resetDate(_ value: Any?) -> Date? {
        if let date = value as? Date { return date.timeIntervalSince1970.isFinite ? date : nil }
        if let number = value as? NSNumber { return epoch(number.doubleValue) }
        guard let text = value as? String, !text.isEmpty else { return nil }
        if let value = Double(text) { return epoch(value) }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = formatter.date(from: text) { return date }
        formatter.formatOptions = [.withInternetDateTime]
        if let date = formatter.date(from: text) { return date }
        // Server fallback: preserve the reported calendar day. A time-only
        // string or a bare timezone cannot identify a reset instant.
        let fallback = DateFormatter()
        fallback.locale = Locale(identifier: "en_US_POSIX")
        fallback.timeZone = TimeZone(secondsFromGMT: 0)
        fallback.dateFormat = "yyyy-MM-dd HH:mm:ss"
        return fallback.date(from: text)
    }

    private static func epoch(_ value: Double) -> Date? {
        guard value.isFinite else { return nil }
        let seconds = value >= 1_000_000_000_000 ? value / 1_000 : value
        guard (1_000_000_000..<253_402_300_800).contains(seconds) else { return nil }
        return Date(timeIntervalSince1970: seconds)
    }

    public struct Window: Equatable {
        public let percent: Double
        public let remaining: Int?
        public let limit: Int?
    }

    public static func window(limit: Int?, consumed: Int?, remaining: Int?, usedPercent: Double?) -> Window? {
        if let limit, limit > 0 {
            let units: Int?
            if let remaining { units = remaining }
            else if let consumed, consumed >= 0 { units = max(0, limit - consumed) }
            else { units = nil }
            if let units, (0...limit).contains(units) {
                return Window(percent: 100 * Double(units) / Double(limit), remaining: units, limit: limit)
            }
        }
        guard let usedPercent, let used = validPercent(usedPercent) else { return nil }
        return Window(percent: 100 - used, remaining: nil, limit: nil)
    }

    public static func fraction(_ value: Any?) -> Double? {
        let amount: Double?
        if let text = value as? String { amount = Double(text) } else { amount = value as? Double }
        guard let amount, amount.isFinite, (0...1).contains(amount) else { return nil }
        return amount
    }
}
