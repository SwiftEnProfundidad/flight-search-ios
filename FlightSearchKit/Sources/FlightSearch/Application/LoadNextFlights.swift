import FlightDomain

public struct LoadNextFlights: Sendable {
    private let paging: any FlightPaging

    public init(paging: some FlightPaging) { self.paging = paging }

    public func callAsFunction(after visible: FlightPage) async throws -> FlightPage {
        guard let cursor = visible.next else { return visible }
        return try await visible.applying(paging.more(cursor))
    }
}
