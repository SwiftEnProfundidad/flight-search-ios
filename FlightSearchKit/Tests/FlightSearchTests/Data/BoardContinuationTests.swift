import FlightData
import FlightDomain
import Foundation
import XCTest

final class BoardContinuationTests: XCTestCase {
    private let city = SearchTerm.prefixes(["barcelona"])

    func testCachedPagesShareFirstDeadline() async throws {
        let clock = TestBoardClock()
        let feed = ScriptedFeed([.success(.sample(["FIRST"], total: 3)), .success(.sample(["LAST"], total: 3, raw: 2)),
                                 .success(.sample(["RENEWED"]))])
        let board = RecentBoard(feed: feed, now: clock.now)
        let first = try await board.first(for: city)
        let next = try XCTUnwrap(first.next)
        clock.set(seconds: 170)
        let second = try await board.more(next)
        XCTAssertEqual(second.page.flights.map(\.service), ["LAST"])
        XCTAssertNil(second.page.next)
        let revisit = try await board.first(for: city)
        XCTAssertEqual(revisit, first)
        let cached = try await board.more(next)
        XCTAssertEqual(cached, .append(second.page))
        clock.set(seconds: 180)
        let renewed = try await board.more(next)
        XCTAssertEqual(renewed, .replace(FlightPage(flights: [FlightSamples.operation("RENEWED")])))
        let calls = await feed.requests
        XCTAssertEqual(calls.map(\.offset), [0, 1, 0])
    }

    func testExpiredContinuationRestartsAtZero() async throws {
        let clock = TestBoardClock()
        let feed = ScriptedFeed([.success(.sample(["OLD"], total: 3)), .failure(URLError(.timedOut)),
                                 .success(.sample(["NEW"]))])
        let board = RecentBoard(feed: feed, now: clock.now)
        let initial = try await board.first(for: city)
        let next = try XCTUnwrap(initial.next)
        clock.set(seconds: 181)
        do {
            _ = try await board.more(next)
            XCTFail("An expired continuation needs a successful refresh")
        } catch { XCTAssertEqual((error as? URLError)?.code, .timedOut) }
        let retry = try await board.more(next)
        XCTAssertEqual(retry, .replace(FlightPage(flights: [FlightSamples.operation("NEW")])))
        let calls = await feed.requests
        XCTAssertEqual(calls.map(\.offset), [0, 0, 0])
    }

    func testOldCursorUsesRenewedBoard() async throws {
        let clock = TestBoardClock()
        let feed = ScriptedFeed([.success(.sample(["OLD"], total: 2)), .success(.sample(["NEW"], total: 2))])
        let board = RecentBoard(feed: feed, now: clock.now)
        let initial = try await board.first(for: city)
        let oldCursor = try XCTUnwrap(initial.next)
        clock.set(seconds: 190)
        let current = try await board.first(for: city)
        let continuation = try await board.more(oldCursor)
        XCTAssertEqual(continuation, .replace(current))
        let requests = await feed.requests
        XCTAssertEqual(requests.map(\.offset), [0, 0])
    }
}
