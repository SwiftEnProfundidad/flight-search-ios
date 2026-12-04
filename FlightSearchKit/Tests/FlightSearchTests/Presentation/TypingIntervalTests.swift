import FlightDomain
import XCTest

@MainActor
final class TypingIntervalTests: XCTestCase {
    func testDebounceSendsOnlySettledInput() async throws {
        let waits: PendingCalls<Duration, Void> = makePendingCalls(2)
        let session = makeSUT(searchRequests: 1, wait: waits.send)
        let earlier = try XCTUnwrap(session.sut.edit("Ma"))
        let interrupted = try await waits.request(0)
        let latest = try XCTUnwrap(session.sut.edit("Mad"))
        let settled = try await waits.request(1)
        XCTAssertTrue(waits.wasCancelled(0))
        XCTAssertEqual(settled.input, .milliseconds(300))
        interrupted.succeed(())
        await earlier.value
        XCTAssertEqual(session.calls.count, 0)
        settled.succeed(())
        let request = try await session.calls.request(0)
        XCTAssertEqual(request.input, .prefixes(["mad"]))
        request.succeed(FlightPage(flights: []))
        await latest.value
        XCTAssertEqual(session.calls.count, 1)
    }
}
