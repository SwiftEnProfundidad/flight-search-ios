import FlightDomain
import XCTest

final class FindFlightsTests: XCTestCase {
    func testBlankInputSkipsRepository() async throws {
        let board = RecordingRepository()
        let search = FindFlights(repository: board)
        for input in ["", "  ", " -- / "] {
            let page = try await search(input)
            XCTAssertNil(page)
        }
        let terms = await board.terms
        XCTAssertEqual(terms, [])
    }

    func testValidInputReturnsTheMatchingRepositoryPage() async throws {
        let board = RecordingRepository()
        let result = try await FindFlights(repository: board)("  MaDrid  ")
        let terms = await board.terms
        XCTAssertEqual(terms, [.prefixes(["madrid"])])
        XCTAssertEqual(result?.flights, [FlightSamples.operation()])
    }
}

private actor RecordingRepository: FlightRepository {
    private(set) var terms: [SearchTerm] = []

    func first(for term: SearchTerm) async throws -> FlightPage {
        terms.append(term)
        return FlightPage(flights: [FlightSamples.operation()])
    }
}
