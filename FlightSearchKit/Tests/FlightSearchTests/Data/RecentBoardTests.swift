import FlightData
import FlightDomain
import Foundation
import XCTest

final class RecentBoardTests: XCTestCase {
    private let madrid = SearchTerm.prefixes(["madrid"])
    private let rome = SearchTerm.prefixes(["rome"])

    func testCacheBoundaryMeasuredFromLoad() async throws {
        let (sut, feed, clock) = makeSUT(replies: [.success(.sample(["FIRST"])), .success(.sample(["FRESH"]))])
        for (second, expected) in [(0, "FIRST"), (179, "FIRST"), (180, "FRESH"), (181, "FRESH")] {
            clock.set(seconds: second)
            let page = try await sut.first(for: madrid)
            XCTAssertEqual(page.flights.map(\.service), [expected], "Second " + String(second))
        }
        await assertOffsets([0, 0], from: feed)
    }

    func testEmptyResultsAreCachedIndependently() async throws {
        let (sut, feed, _) = makeSUT(replies: [.success(.sample([])), .success(.sample(["ROM"]))])
        for (query, expected) in [(madrid, []), (rome, ["ROM"]), (madrid, []), (rome, ["ROM"])] {
            let page = try await sut.first(for: query)
            XCTAssertEqual(page.flights.map(\.service), expected)
        }
        let calls = await feed.requests
        XCTAssertEqual(calls.map(\.term), [madrid, rome])
    }

    func testFailedRefreshRemainsRetryable() async throws {
        let (sut, _, clock) = makeSUT(replies: [.success(.sample(["OLD"])), .failure(URLError(.timedOut)), .success(.sample(["NEW"]))])
        _ = try await sut.first(for: madrid)
        clock.set(seconds: 180)
        do {
            _ = try await sut.first(for: madrid)
            XCTFail("Expired data cannot satisfy a refresh")
        } catch { XCTAssertEqual((error as? URLError)?.code, .timedOut) }
        let retried = try await sut.first(for: madrid)
        XCTAssertEqual(retried.flights.map(\.service), ["NEW"])
    }
}
