import FlightData
import FlightDomain
import Foundation
import XCTest

final class BoardContinuationTests: XCTestCase {
    private let city = SearchTerm.prefixes(["barcelona"])

    func testCachedPagesShareFirstDeadline() async throws {
        let (sut, feed, clock) = makeSUT(replies: [.success(.sample(["FIRST"], total: 3)), .success(.sample(["LAST"], total: 3, raw: 2)),
                                 .success(.sample(["RENEWED"]))])
        let first = try await sut.first(for: city)
        let next = try XCTUnwrap(first.next)
        clock.set(seconds: 170)
        let second = try await sut.more(next)
        XCTAssertEqual(second.page.flights.map(\.service), ["LAST"])
        XCTAssertNil(second.page.next)
        let revisit = try await sut.first(for: city)
        XCTAssertEqual(revisit, first)
        let cached = try await sut.more(next)
        XCTAssertEqual(cached, .append(second.page))
        clock.set(seconds: 180)
        let renewed = try await sut.more(next)
        XCTAssertEqual(renewed, .replace(FlightPage(flights: [FlightSamples.operation("RENEWED")])))
        await assertOffsets([0, 1, 0], from: feed)
    }

    func testExpiredContinuationRestartsAtZero() async throws {
        let (sut, feed, clock) = makeSUT(replies: [.success(.sample(["OLD"], total: 3)), .failure(URLError(.timedOut)),
                                 .success(.sample(["NEW"]))])
        let initial = try await sut.first(for: city)
        let next = try XCTUnwrap(initial.next)
        clock.set(seconds: 181)
        do {
            _ = try await sut.more(next)
            XCTFail("An expired continuation needs a successful refresh")
        } catch { XCTAssertEqual((error as? URLError)?.code, .timedOut) }
        let retry = try await sut.more(next)
        XCTAssertEqual(retry, .replace(FlightPage(flights: [FlightSamples.operation("NEW")])))
        await assertOffsets([0, 0, 0], from: feed)
    }

    func testOldCursorUsesRenewedBoard() async throws {
        let (sut, feed, clock) = makeSUT(replies: [.success(.sample(["OLD"], total: 2)), .success(.sample(["NEW"], total: 2))])
        let initial = try await sut.first(for: city)
        let oldCursor = try XCTUnwrap(initial.next)
        clock.set(seconds: 190)
        let current = try await sut.first(for: city)
        let continuation = try await sut.more(oldCursor)
        XCTAssertEqual(continuation, .replace(current))
        await assertOffsets([0, 0], from: feed)
    }

    func testExpiryDuringContinuationDiscardsItsRows() async throws {
        let (sut, feed, clock) = makeSUT(pending: 3)
        let term = city
        let first = Task { try await sut.first(for: term) }
        try await feed.calls.request(0).succeed(.sample(["FIRST"], total: 3))
        let page = try await first.value
        let cursor = try XCTUnwrap(page.next)
        let load = Task { try await sut.more(cursor) }
        let stale = try await feed.calls.request(1)
        clock.set(seconds: 180)
        stale.succeed(.sample(["OBSOLETE"]))
        let refresh = try await feed.calls.request(2)
        XCTAssertEqual(refresh.input.offset, 0)
        refresh.succeed(.sample(["FRESH"]))
        let change = try await load.value
        XCTAssertEqual(change, .replace(FlightPage(flights: [FlightSamples.operation("FRESH")])))
    }
}
