import Foundation

/// A Gregorian civil date, independent of time zone and daylight-saving changes.
/// The encoded form is the ISO-style date string, never a UTC instant.
public struct LocalDay: RawRepresentable, Codable, Comparable, Hashable, Sendable {
    public let rawValue: String

    public init?(rawValue: String) {
        let bytes = Array(rawValue.utf8)
        guard bytes.count == 10, bytes[4] == 45, bytes[7] == 45,
              bytes.enumerated().allSatisfy({ [4, 7].contains($0.offset) || (48...57).contains($0.element) }),
              let year = Int(rawValue.prefix(4)), year >= 1,
              let month = Int(rawValue.dropFirst(5).prefix(2)),
              let day = Int(rawValue.suffix(2)),
              let date = Self.utcCalendar.date(from: DateComponents(year: year, month: month, day: day))
        else { return nil }
        let check = Self.utcCalendar.dateComponents([.year, .month, .day], from: date)
        guard check.year == year, check.month == month, check.day == day else { return nil }
        self.rawValue = rawValue
    }

    public init(date: Date, calendar: Calendar = .current) {
        // Keep the caller's time zone, but never its possibly non-Gregorian calendar.
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        let parts = gregorian.dateComponents([.year, .month, .day], from: date)
        let year = parts.year ?? 1
        precondition((1...9999).contains(year), "LocalDay supports years 0001...9999")
        self.rawValue = String(format: "%04d-%02d-%02d", year, parts.month ?? 1, parts.day ?? 1)
    }

    public static var today: LocalDay { LocalDay(date: Date()) }

    /// Local noon makes date-picker conversion stable around midnight transitions.
    public func asDate(calendar: Calendar = .current) -> Date {
        var gregorian = Calendar(identifier: .gregorian)
        gregorian.timeZone = calendar.timeZone
        var parts = components
        parts.hour = 12
        return gregorian.date(from: parts) ?? utcDate
    }

    public func adding(days: Int) -> LocalDay {
        let shifted = Self.utcCalendar.date(byAdding: .day, value: days, to: utcDate)!
        return LocalDay(date: shifted, calendar: Self.utcCalendar)
    }

    public func days(to other: LocalDay) -> Int {
        Self.utcCalendar.dateComponents([.day], from: utcDate, to: other.utcDate).day!
    }

    public static func < (lhs: LocalDay, rhs: LocalDay) -> Bool { lhs.rawValue < rhs.rawValue }

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        let value = try container.decode(String.self)
        guard let valid = LocalDay(rawValue: value) else {
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "日期必须是有效的 YYYY-MM-DD 公历日期")
        }
        self = valid
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(rawValue)
    }

    private var components: DateComponents {
        DateComponents(
            year: Int(rawValue.prefix(4))!,
            month: Int(rawValue.dropFirst(5).prefix(2))!,
            day: Int(rawValue.suffix(2))!
        )
    }

    private var utcDate: Date { Self.utcCalendar.date(from: components)! }

    private static var utcCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }
}
