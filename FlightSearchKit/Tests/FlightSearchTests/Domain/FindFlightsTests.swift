import FlightDomain
import XCTest

final class FindFlightsTests: XCTestCase {
    func testBlankInputSkipsRepository() async throws {
        let (sut, board) = makeSUT()
        for input in ["", "  ", " -- / "] {
            let page = try await sut(input)
            XCTAssertNil(page)
        }
        let terms = await board.terms
        XCTAssertEqual(terms, [])
    }

    func testValidInputReturnsTheMatchingRepositoryPage() async throws {
        let (sut, board) = makeSUT()
        let result = try await sut("  MaDrid  ")
        let terms = await board.terms
        XCTAssertEqual(terms, [.prefixes(["madrid"])])
        XCTAssertEqual(result?.flights, [FlightSamples.operation()])
    }
    private func makeSUT(file: StaticString = #filePath, line: UInt = #line) -> (FindFlights, RecordingRepository) {
        let board = RecordingRepository()
        trackForMemoryLeaks(board, file: file, line: line)
        return (FindFlights(repository: board), board)
    }
}

private actor RecordingRepository: FlightRepository {
    private(set) var terms: [SearchTerm] = []

    func first(for term: SearchTerm) async throws -> FlightPage {
        terms.append(term)
        return FlightPage(flights: [FlightSamples.operation()])
    }
}
