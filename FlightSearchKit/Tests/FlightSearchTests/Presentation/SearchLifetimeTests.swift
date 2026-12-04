import FlightDomain
import FlightPresentation
import XCTest

@MainActor
final class SearchLifetimeTests: XCTestCase {
    func testReleasingSearchBoardCancelsOutstandingWork() async throws {
        let calls = PendingCalls<SearchTerm, FlightPage>(1)
        var sut: SearchBoard? = makeSUT(searching: SearchDouble(firstPage: calls.send))
        weak var owner = sut
        let search = try XCTUnwrap(sut?.edit("Madrid"))
        let pending = try await calls.request(0)

        sut = nil

        XCTAssertNil(owner)
        XCTAssertTrue(calls.wasCancelled(0), "Releasing the board must cancel the outstanding request")
        pending.succeed(FlightPage(flights: []))
        await search.value
    }
}
