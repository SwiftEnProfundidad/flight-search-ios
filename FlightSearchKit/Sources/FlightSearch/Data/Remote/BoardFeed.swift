import FlightDomain

public protocol BoardFeed: Sendable {
    func read(_ term: SearchTerm, offset: Int) async throws -> BoardBatch
}

public struct BoardBatch: Sendable {
    public let flights: [FlightOperation]
    public let received: Int
    public let total: Int

    public init(flights: [FlightOperation], received: Int, total: Int) {
        self.flights = flights
        self.received = received
        self.total = total
    }
}
