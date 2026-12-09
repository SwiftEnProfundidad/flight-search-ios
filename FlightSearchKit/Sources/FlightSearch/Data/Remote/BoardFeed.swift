import FlightDomain

public protocol BoardFeed: Sendable {
    func read(_ term: SearchTerm, offset: Int) async throws -> BoardBatch
}

public struct BoardBatch: Sendable {
    public let flights: [FlightOperation]
    public let received: Int
    public let total: Int
    let precedingIDs: [FlightOperation.ID]?
    let precedingFlights: [FlightOperation]?

    /// Mutable feeds pass earlier flights in source order so the repository can compare their visible fields.
    public init(flights: [FlightOperation], received: Int, total: Int, precedingIDs: [FlightOperation.ID]? = nil,
                precedingFlights: [FlightOperation]? = nil) {
        self.flights = flights
        self.received = received
        self.total = total
        self.precedingIDs = precedingIDs
        self.precedingFlights = precedingFlights
    }
}
