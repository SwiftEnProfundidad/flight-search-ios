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
