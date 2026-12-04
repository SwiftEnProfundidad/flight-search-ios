public struct FlightPage: Equatable, Sendable {
    public let flights: [FlightOperation]

    public init(flights: [FlightOperation]) { self.flights = flights }
}
