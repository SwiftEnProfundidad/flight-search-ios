public struct PageChange: Equatable, Sendable {
    private enum Mode { case append, replace }

    public let page: FlightPage
    private let mode: Mode

    public static func append(_ page: FlightPage) -> Self { Self(page: page, mode: .append) }
    public static func replace(_ page: FlightPage) -> Self { Self(page: page, mode: .replace) }

    func applied(to visible: FlightPage) -> FlightPage {
        switch mode {
        case .append: FlightPage(flights: visible.flights + page.flights, total: page.total, next: page.next)
        case .replace: page
        }
    }
}

public protocol FlightPaging: Sendable {
    func more(_ cursor: PageCursor) async throws -> PageChange
}
