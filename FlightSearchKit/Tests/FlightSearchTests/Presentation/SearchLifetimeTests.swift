import FlightDomain
import FlightPresentation
import XCTest

@MainActor
final class SearchLifetimeTests: XCTestCase {
    func testReleasingSearchBoardCancelsOutstandingWork() async throws {
        let calls: PendingCalls<SearchTerm, FlightPage> = makePendingCalls(1)
        var sut: SearchBoard? = makeSUT(searching: SearchDouble(firstPage: calls.send))
        let ownerWasReleased = { [weak owner = sut] in owner == nil }
        let search = try XCTUnwrap(sut?.edit("Madrid"))
        let pending = try await calls.request(0)

        sut = nil

        XCTAssertTrue(ownerWasReleased())
        XCTAssertTrue(calls.wasCancelled(0), "Releasing the board must cancel the outstanding request")
        pending.succeed(FlightPage(flights: []))
        await search.value
    }
}
