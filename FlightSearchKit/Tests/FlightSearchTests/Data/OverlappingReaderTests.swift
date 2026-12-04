import FlightData
import FlightDomain
import XCTest

final class OverlappingReaderTests: XCTestCase {
    private let term = SearchTerm.prefixes(["mad"])

    func testOlderFirstPageCannotOverwriteNewerSuccess() async throws {
        let (sut, feed, _) = makeSUT(pending: 2)
        let term = self.term
        try await finishNewestFirst(feed: feed, offset: 0) { try await sut.first(for: term) }
        let cached = try await sut.first(for: term)
        XCTAssertEqual(cached.flights.map(\.service), ["NEW"])
    }

    func testNewestSuccessfulContinuationOwnsTheCache() async throws {
        let (sut, feed, _) = makeSUT(pending: 3)
        let term = self.term
        let first = Task { try await sut.first(for: term) }
        try await feed.calls.request(0).succeed(.sample(["FIRST"], total: 3))
        let page = try await first.value
        let cursor = try XCTUnwrap(page.next)
        try await finishNewestFirst(feed: feed, offset: 1) { try await sut.more(cursor).page }
        let cached = try await sut.more(cursor)
        XCTAssertEqual(cached.page.flights.map(\.service), ["NEW"])
    }

    func testObsoleteResponseCannotRestartAnExpiredWindow() async throws {
        let (sut, feed, clock) = makeSUT(pending: 3)
        let city = term
        let older = Task { try await sut.first(for: city) }
        let obsolete = try await feed.calls.request(0)
        let newer = Task { try await sut.first(for: city) }
        try await feed.calls.request(1).succeed(.sample(["NEWER"]))
        _ = try await newer.value
        clock.set(seconds: 180)
        obsolete.succeed(.sample(["OBSOLETE"]))
        do {
            try await feed.calls.request(2).succeed(.sample(["CURRENT"]))
        } catch {
            return XCTFail("An obsolete reply must trigger a fresh first page at the deadline")
        }
        let returned = try await older.value
        let cached = try await sut.first(for: city)
        XCTAssertEqual(returned.flights.map(\.service), ["CURRENT"])
        XCTAssertEqual(returned, cached)
    }

    private func finishNewestFirst(feed: ControlledFeed, offset: Int,
                                   read: @escaping @Sendable () async throws -> FlightPage) async throws {
        let older = Task { try await read() }
        let firstCall = try await feed.calls.request(offset)
        let newer = Task { try await read() }
        let secondCall = try await feed.calls.request(offset + 1)
        secondCall.succeed(.sample(["NEW"]))
        _ = try await newer.value
        firstCall.succeed(.sample(["OLD"]))
        _ = try await older.value
    }
}
