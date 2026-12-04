import FlightApplication
import FlightDomain
import XCTest

final class LoadNextFlightsTests: XCTestCase {
    func testExhaustedPageSkipsPaginationPort() async throws {
        let calls = PendingCalls<PageCursor, PageChange>(0)
        let exhausted = FlightPage(flights: [FlightSamples.operation()])
        let returned = try await LoadNextFlights(paging: PagingDouble(next: calls.send))(after: exhausted)
        XCTAssertEqual(returned, exhausted)
        XCTAssertEqual(calls.count, 0)
    }

    func testRenewedWindowReplacesThePreviouslyVisibleFlights() async throws {
        let cursor = PageCursor(term: .prefixes(["mad"]), offset: 1, edition: UUID())
        let visible = FlightPage(flights: [FlightSamples.operation("OLD")], total: 2, next: cursor)
        let fresh = FlightPage(flights: [FlightSamples.operation("CURRENT")])
        let load = LoadNextFlights(paging: PagingDouble { requested in
            XCTAssertEqual(requested, cursor)
            return .replace(fresh)
        })
        let result = try await load(after: visible)
        XCTAssertEqual(result, fresh)
    }
}
