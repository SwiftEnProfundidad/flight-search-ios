import FlightDomain

public protocol BoardFeed: Sendable {
    func open(_ term: SearchTerm) async throws -> BoardBatch
    func read(_ term: SearchTerm, offset: Int) async throws -> BoardBatch
    func read(_ term: SearchTerm, offset: Int, continuing edition: BoardBatch) async throws -> BoardBatch
}

public extension BoardFeed {
    /// Begin a fresh edition. A complete result can travel with its first batch.
    func open(_ term: SearchTerm) async throws -> BoardBatch { try await read(term, offset: 0) }
    func read(_ term: SearchTerm, offset: Int, continuing edition: BoardBatch) async throws -> BoardBatch {
        try await read(term, offset: offset)
    }
}

public struct BoardBatch: Sendable {
    public let flights: [FlightOperation]
    public let received: Int
    public let total: Int
    let precedingIDs: [FlightOperation.ID]?
    let precedingFlights: [FlightOperation]?
    var snapshot: BoardSnapshot?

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

struct BoardSnapshot: Sendable {
    let query: SearchTerm
    let revision: String
    let rows: [FlightOperation?]
    let pageSize: Int

    var checksForChanges: Bool {
        if case let .prefixes(words) = query { return words.isEmpty }
        return true
    }

    func batch(at offset: Int) -> BoardBatch {
        let slice = rows.dropFirst(offset).prefix(pageSize)
        var batch = BoardBatch(flights: slice.compactMap { $0 }, received: slice.count, total: rows.count)
        batch.snapshot = self
        return batch
    }
}
