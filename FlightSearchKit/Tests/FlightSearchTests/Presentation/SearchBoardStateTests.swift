import FlightDomain
import Foundation
import XCTest

@MainActor
final class SearchBoardStateTests: XCTestCase {
    func testRetryAfterUnavailableBoard() async throws {
        let session = makeSUT(searchRequests: 2)
        let (failed, first) = try await session.start("Madrid", at: 0)
        XCTAssertEqual(session.sut.phase, .searching)
        first.fail(URLError(.notConnectedToInternet))
        await failed.value
        XCTAssertEqual(session.sut.phase, .unavailable)

        let retry = try XCTUnwrap(session.sut.retry())
        let second = try await session.calls.request(1)
        XCTAssertEqual(second.input, .prefixes(["madrid"]))
        let result = FlightPage(flights: [FlightSamples.operation()])
        second.succeed(result)
        await retry.value
        XCTAssertEqual(session.sut.phase, .matches(result))
    }

    func testEmptyAndBlankHaveDifferentStates() async throws {
        let session = makeSUT(searchRequests: 1)
        XCTAssertNil(session.sut.edit(" -- "))
        XCTAssertEqual(session.sut.phase, .idle)
        let (search, request) = try await session.start("Rome", at: 0)
        request.succeed(FlightPage(flights: []))
        await search.value
        XCTAssertEqual(session.sut.phase, .noMatches)
        XCTAssertEqual(session.calls.count, 1)
    }
}
