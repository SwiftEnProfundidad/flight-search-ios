import FlightApplication
import FlightDomain
import XCTest

final class LoadNextFlightsTests: XCTestCase {
    func testExhaustedPageSkipsPaginationPort() async throws {
        let (sut, calls) = makeSUT(pendingPages: 0)
        let exhausted = FlightPage(flights: [FlightSamples.operation()])
        let returned = try await sut(after: exhausted)
        XCTAssertEqual(returned, exhausted)
        XCTAssertEqual(calls.count, 0)
    }

    func testRenewedWindowReplacesThePreviouslyVisibleFlights() async throws {
        let (sut, calls) = makeSUT(pendingPages: 1)
        let cursor = PageCursor(term: .prefixes(["mad"]), offset: 1, edition: UUID())
        let visible = FlightPage(flights: [FlightSamples.operation("OLD")], total: 2, next: cursor)
        let fresh = FlightPage(flights: [FlightSamples.operation("CURRENT")])
        let load = Task { try await sut(after: visible) }
        let request = try await calls.request(0)
        XCTAssertEqual(request.input, cursor)
        request.succeed(.replace(fresh))
        let result = try await load.value
        XCTAssertEqual(result, fresh)
    }

    private func makeSUT(pendingPages: Int, file: StaticString = #filePath, line: UInt = #line)
        -> (sut: LoadNextFlights, calls: PendingCalls<PageCursor, PageChange>) {
        let calls: PendingCalls<PageCursor, PageChange> = makePendingCalls(pendingPages, file: file, line: line)
        return (LoadNextFlights(paging: PagingDouble(next: calls.send)), calls)
    }
}
