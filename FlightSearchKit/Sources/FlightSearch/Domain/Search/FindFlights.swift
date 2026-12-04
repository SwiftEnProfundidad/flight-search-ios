public protocol FlightRepository: Sendable {
    func first(for term: SearchTerm) async throws -> FlightPage
}

public struct FindFlights: Sendable {
    private let repository: any FlightRepository

    public init(repository: some FlightRepository) {
        self.repository = repository
    }

    public func callAsFunction(_ input: String) async throws -> FlightPage? {
        guard let term = SearchTerm.parse(input) else { return nil }
        return try await self(term)
    }

    public func callAsFunction(_ term: SearchTerm) async throws -> FlightPage {
        try await repository.first(for: term)
    }
}
