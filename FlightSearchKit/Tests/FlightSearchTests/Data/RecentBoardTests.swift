import FlightData
import FlightDomain
import Foundation
import XCTest

final class RecentBoardTests: XCTestCase {
    private let madrid = SearchTerm.prefixes(["madrid"])
    private let rome = SearchTerm.prefixes(["rome"])

    func testReadingAnotherKeyReleasesExpiredSnapshots() {
        let deadline = Duration.seconds(180)
        final class Payload: Sendable {}
        var storage = ExpiringCache<SearchTerm, Payload>()
        weak var first: Payload?
        weak var other: Payload?
        weak var fresh: Payload?
        func save(_ term: SearchTerm, until expiry: Duration) -> Payload {
            let payload = Payload()
            trackForMemoryLeaks(payload)
            storage.insert(payload, for: term, until: expiry)
            return payload
        }
        first = save(madrid, until: deadline)
        other = save(rome, until: deadline)
        let paris = SearchTerm.prefixes(["paris"])
        fresh = save(paris, until: deadline + .seconds(1))
        XCTAssertNotNil(first)
        XCTAssertNotNil(other)
        XCTAssertTrue(storage.value(for: paris, at: deadline) === fresh)
        XCTAssertNil(first)
        XCTAssertNil(other)
        XCTAssertNotNil(fresh)
    }

    func testAccentedPrefixesShareTheWireQueryAndCachedPage() async throws {
        let (sut, feed, _) = makeSUT(replies: [.success(.sample(["PAR1"]))])
        let first = try XCTUnwrap(SearchTerm.parse("París"))
        let second = try XCTUnwrap(SearchTerm.parse("PARIS"))
        XCTAssertEqual(first, second)
        let url = try BoardEndpoint().url(for: first, offset: 0)
        let parameters = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        XCTAssertEqual(parameters?.first { $0.name == "q" }?.value, "paris:*")
        for spelling in [first, second] {
            let page = try await sut.first(for: spelling)
            XCTAssertEqual(page.flights.map(\.service), ["PAR1"])
        }
        await assertOffsets([0], from: feed)
    }

    func testReorderedAndRepeatedPrefixesReuseCachedPages() async throws {
        let (sut, feed, _) = makeSUT(replies: [.success(.sample(["FIRST"], total: 2)), .success(.sample(["NEXT"], total: 2))])
        for spelling in ["Madrid Iberia", "Iberia Madrid", "Madrid Iberia Madrid", "TLV Iberia Madrid"] {
            let query = try XCTUnwrap(SearchTerm.parse(spelling))
            let first = try await sut.first(for: query)
            let next = try await sut.more(XCTUnwrap(first.next))
            XCTAssertEqual(first.applying(next).flights.map(\.service), ["FIRST", "NEXT"], spelling)
        }
        await assertOffsets([0, 1], from: feed)
    }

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
