import FlightDomain
import XCTest

@MainActor
final class TypingIntervalTests: XCTestCase {
    func testDebounceSendsOnlySettledInput() async throws {
        let waits: PendingCalls<Duration, Void> = makePendingCalls(2)
        let repository = makeRecordingRepository()
        let sut = makeSUT(searching: repository, wait: waits.send)
        let earlier = try XCTUnwrap(sut.edit("Ma"))
        let interrupted = try await waits.request(0)
        let latest = try XCTUnwrap(sut.edit("Mad"))
        let settled = try await waits.request(1)
        XCTAssertTrue(waits.wasCancelled(0))
        XCTAssertEqual(settled.input, .milliseconds(300))
        interrupted.succeed(())
        await earlier.value
        let interruptedTerms = await repository.terms
        XCTAssertTrue(interruptedTerms.isEmpty, "Interrupted input reached the repository")
        settled.succeed(())
        await latest.value
        let sent = await repository.terms
        XCTAssertEqual(sent, [.prefixes(["mad"])])
    }
}
