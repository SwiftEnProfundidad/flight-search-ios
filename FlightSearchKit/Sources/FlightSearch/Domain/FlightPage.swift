import Foundation

public struct PageCursor: Equatable, Sendable {
    public let term: SearchTerm
    public let offset: Int
    public let edition: UUID

    public init(term: SearchTerm, offset: Int, edition: UUID) {
        self.term = term
        self.offset = offset
        self.edition = edition
    }
}

public struct FlightPage: Equatable, Sendable {
    public let flights: [FlightOperation]
    public let total: Int
    public let next: PageCursor?

    public init(flights: [FlightOperation], total: Int? = nil, next: PageCursor? = nil) {
        let unique = Dictionary(flights.map { ($0.id, $0) }, uniquingKeysWith: { _, latest in latest })
        self.flights = unique.values.sorted { left, right in
            (left.scheduled, left.service, left.counterpart.code, left.direction.rawValue)
                < (right.scheduled, right.service, right.counterpart.code, right.direction.rawValue)
        }
        self.total = total ?? flights.count
        self.next = next
    }

    public func applying(_ change: PageChange) -> Self {
        switch change {
        case let .replace(page): page
        case let .append(page): Self(flights: flights + page.flights, total: page.total, next: page.next)
        }
    }
}

public enum PageChange: Equatable, Sendable {
    case replace(FlightPage)
    case append(FlightPage)

    public var page: FlightPage {
        switch self {
        case let .replace(page), let .append(page): page
        }
    }
}

public protocol FlightPaging: Sendable {
    func more(_ cursor: PageCursor) async throws -> PageChange
}
