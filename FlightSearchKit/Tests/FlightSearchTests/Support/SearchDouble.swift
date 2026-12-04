import FlightDomain

struct SearchDouble: FlightRepository {
    let firstPage: @Sendable (SearchTerm) async throws -> FlightPage

    func first(for term: SearchTerm) async throws -> FlightPage { try await firstPage(term) }
}
