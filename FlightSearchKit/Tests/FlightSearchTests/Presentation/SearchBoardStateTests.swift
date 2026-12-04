import FlightDomain
import FlightPresentation
import Foundation
import XCTest

@MainActor
final class SearchBoardStateTests: XCTestCase {
    func testRetryAfterUnavailableBoard() async throws {
        let calls = PendingCalls<SearchTerm, FlightPage>(2)
        let model = SearchBoard(search: FindFlights(repository: SearchDouble(firstPage: calls.send)), paging: PagingDouble(), wait: { _ in })
        let failed = try XCTUnwrap(model.edit("Madrid"))
        XCTAssertEqual(model.phase, .searching)
        try await calls.request(0).fail(URLError(.notConnectedToInternet))
        await failed.value
        XCTAssertEqual(model.phase, .unavailable)

        let retry = try XCTUnwrap(model.retry())
        let second = try await calls.request(1)
        XCTAssertEqual(second.input, .prefixes(["madrid"]))
        let result = FlightPage(flights: [FlightSamples.operation()])
        second.succeed(result)
        await retry.value
        XCTAssertEqual(model.phase, .matches(result))
    }

    func testEmptyAndBlankHaveDifferentStates() async throws {
        let calls = PendingCalls<SearchTerm, FlightPage>(1)
        let model = SearchBoard(search: FindFlights(repository: SearchDouble(firstPage: calls.send)), paging: PagingDouble(), wait: { _ in })
        XCTAssertNil(model.edit(" -- "))
        XCTAssertEqual(model.phase, .idle)
        let search = try XCTUnwrap(model.edit("Rome"))
        try await calls.request(0).succeed(FlightPage(flights: []))
        await search.value
        XCTAssertEqual(model.phase, .noMatches)
        XCTAssertEqual(calls.count, 1)
    }
}
