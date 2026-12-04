import FlightData
import FlightDomain
import Foundation
import XCTest

final class RecentBoardTests: XCTestCase {
    private let madrid = SearchTerm.prefixes(["madrid"])
    private let rome = SearchTerm.prefixes(["rome"])

    func testCacheBoundaryMeasuredFromLoad() async throws {
        let clock = TestBoardClock()
        let feed = ScriptedFeed([.success(.sample(["FIRST"])), .success(.sample(["FRESH"]))])
        let board = RecentBoard(feed: feed, now: clock.now)
        for (second, expected) in [(0, "FIRST"), (179, "FIRST"), (180, "FRESH"), (181, "FRESH")] {
            clock.set(seconds: second)
            let page = try await board.first(for: madrid)
            XCTAssertEqual(page.flights.map(\.service), [expected], "Second " + String(second))
        }
        let calls = await feed.requests
        XCTAssertEqual(calls.map(\.offset), [0, 0])
    }

    func testEmptyResultsAreCachedIndependently() async throws {
        let feed = ScriptedFeed([.success(.sample([])), .success(.sample(["ROM"]))])
        let board = RecentBoard(feed: feed)
        for (query, expected) in [(madrid, []), (rome, ["ROM"]), (madrid, []), (rome, ["ROM"])] {
            let page = try await board.first(for: query)
            XCTAssertEqual(page.flights.map(\.service), expected)
        }
        let calls = await feed.requests
        XCTAssertEqual(calls.map(\.term), [madrid, rome])
    }

    func testFailedRefreshRemainsRetryable() async throws {
        let clock = TestBoardClock()
        let feed = ScriptedFeed([.success(.sample(["OLD"])), .failure(URLError(.timedOut)), .success(.sample(["NEW"]))])
        let board = RecentBoard(feed: feed, now: clock.now)
        _ = try await board.first(for: madrid)
        clock.set(seconds: 180)
        do {
            _ = try await board.first(for: madrid)
            XCTFail("Expired data cannot satisfy a refresh")
        } catch { XCTAssertEqual((error as? URLError)?.code, .timedOut) }
        let retried = try await board.first(for: madrid)
        XCTAssertEqual(retried.flights.map(\.service), ["NEW"])
    }
}
