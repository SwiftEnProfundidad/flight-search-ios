import FlightDomain

public struct LoadNextFlights: Sendable {
    private let paging: any FlightPaging

    public init(paging: some FlightPaging) { self.paging = paging }

    public func callAsFunction(after visible: FlightPage) async throws -> FlightPage {
        guard let cursor = visible.next else { return visible }
        let change = try await paging.more(cursor)
        return visible.applying(change)
    }
}
