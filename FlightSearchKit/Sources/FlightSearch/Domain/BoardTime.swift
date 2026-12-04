import Foundation

public struct BoardTime: Hashable, Comparable, Sendable {
    public static let displayZone = TimeZone.gmt
    public let date: Date

    public init?(_ stamp: String) {
        guard let match = stamp.wholeMatch(of: /([0-9]{4})-([0-9]{2})-([0-9]{2})T([0-9]{2}):([0-9]{2}):([0-9]{2})/) else { return nil }
        let parts = DateComponents(year: Int(match.1), month: Int(match.2), day: Int(match.3),
                                   hour: Int(match.4), minute: Int(match.5), second: Int(match.6))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = Self.displayZone
        let fields: Set<Calendar.Component> = [.year, .month, .day, .hour, .minute, .second]
        guard let date = calendar.date(from: parts), calendar.dateComponents(fields, from: date) == parts else {
            return nil
        }
        self.date = date
    }

    public static func < (lhs: Self, rhs: Self) -> Bool { lhs.date < rhs.date }
}
