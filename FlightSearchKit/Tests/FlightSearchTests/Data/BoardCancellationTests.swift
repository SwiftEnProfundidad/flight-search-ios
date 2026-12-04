import FlightData
import FlightDomain
import Foundation
import XCTest

final class BoardCancellationTests: XCTestCase {
    func testCancelledSuccessNeverWarmsTheCache() async throws {
        for paging in [false, true] { try await exercise(paging: paging, lateFailure: false) }
    }

    func testCancellationWinsOverTransportError() async throws {
        for paging in [false, true] { try await exercise(paging: paging, lateFailure: true) }
    }

    private func exercise(paging: Bool, lateFailure: Bool) async throws {
        let (sut, feed, _) = makeSUT(pending: paging ? 3 : 2)
        let term = SearchTerm.prefixes(["mad"])
        var cursor: PageCursor?
        if paging {
            cursor = try await feed.nextCursor(on: sut, for: term, first: .sample(["FIRST"], total: 2))
        }
        let bookmark = cursor
        let read: @Sendable () async throws -> FlightPage = {
            if let bookmark { return try await sut.more(bookmark).page }
            return try await sut.first(for: term)
        }
        let index = paging ? 1 : 0
        let cancelled = Task { try await read() }
        let pending = try await feed.calls.request(index)
        cancelled.cancel()
        XCTAssertTrue(feed.calls.wasCancelled(index))
        if lateFailure { pending.fail(URLError(.timedOut)) } else { pending.succeed(.sample(["OBSOLETE"], total: index + 1)) }
        do {
            _ = try await cancelled.value
            XCTFail("Expected a cancelled search")
            return
        } catch { XCTAssertTrue(error is CancellationError, "Expected a cancelled search, got " + String(describing: error)) }
        let retry = Task { try await read() }
        let current = try await feed.calls.request(index + 1)
        XCTAssertEqual(current.input.offset, index)
        current.succeed(.sample(["CURRENT"], total: index + 1))
        let result = try await retry.value
        XCTAssertEqual(result.flights.map(\.service), ["CURRENT"])
    }
}
