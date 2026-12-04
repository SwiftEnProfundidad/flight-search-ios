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
        let feed = ControlledFeed(paging ? 3 : 2)
        let board = RecentBoard(feed: feed)
        let term = SearchTerm.prefixes(["mad"])
        var cursor: PageCursor?
        if paging {
            let initial = Task { try await board.first(for: term) }
            try await feed.calls.request(0).succeed(.sample(["FIRST"], total: 2))
            let first = try await initial.value
            cursor = try XCTUnwrap(first.next)
        }
        let bookmark = cursor
        let read: @Sendable () async throws -> FlightPage = {
            if let bookmark { return try await board.more(bookmark).page }
            return try await board.first(for: term)
        }
        let index = paging ? 1 : 0
        let cancelled = Task { try await read() }
        let pending = try await feed.calls.request(index)
        cancelled.cancel()
        XCTAssertTrue(feed.calls.wasCancelled(index))
        if lateFailure { pending.fail(URLError(.timedOut)) } else { pending.succeed(.sample(["OBSOLETE"])) }
        do {
            _ = try await cancelled.value
            XCTFail("Expected a cancelled search")
            return
        } catch { XCTAssertTrue(error is CancellationError, "Expected a cancelled search, got " + String(describing: error)) }
        let retry = Task { try await read() }
        let current = try await feed.calls.request(index + 1)
        XCTAssertEqual(current.input.offset, index)
        current.succeed(.sample(["CURRENT"]))
        let result = try await retry.value
        XCTAssertEqual(result.flights.map(\.service), ["CURRENT"])
    }
}
