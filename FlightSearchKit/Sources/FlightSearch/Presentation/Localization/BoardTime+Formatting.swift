import FlightDomain
import Foundation

extension BoardTime {
    public func formatted(for locale: Locale) -> String {
        date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: locale,
                                        calendar: Calendar(identifier: .gregorian), timeZone: Self.displayZone))
    }
}
