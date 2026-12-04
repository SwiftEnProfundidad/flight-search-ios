import FlightDomain
import XCTest

actor RecordingRepository: FlightRepository {
    private(set) var terms: [SearchTerm] = []

    func first(for term: SearchTerm) async throws -> FlightPage {
        terms.append(term)
        return FlightPage(flights: [FlightSamples.operation()])
    }
}

extension XCTestCase {
    func makeRecordingRepository(file: StaticString = #filePath, line: UInt = #line) -> RecordingRepository {
        let board = RecordingRepository()
        trackForMemoryLeaks(board, file: file, line: line)
        return board
    }
}
