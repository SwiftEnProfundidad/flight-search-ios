import FlightData
import FlightDomain
import XCTest

final class OverlappingReaderTests: XCTestCase {
    private let term = SearchTerm.prefixes(["mad"])

    func testOlderFirstPageCannotOverwriteNewerSuccess() async throws {
        let feed = ControlledFeed(2)
        let board = RecentBoard(feed: feed)
        let term = self.term
        try await finishNewestFirst(feed: feed, offset: 0) { try await board.first(for: term) }
        let cached = try await board.first(for: term)
        XCTAssertEqual(cached.flights.map(\.service), ["NEW"])
    }

    func testNewestSuccessfulContinuationOwnsTheCache() async throws {
        let feed = ControlledFeed(3)
        let board = RecentBoard(feed: feed)
        let term = self.term
        let first = Task { try await board.first(for: term) }
        try await feed.calls.request(0).succeed(.sample(["FIRST"], total: 3))
        let page = try await first.value
        let cursor = try XCTUnwrap(page.next)
        try await finishNewestFirst(feed: feed, offset: 1) { try await board.more(cursor).page }
        let cached = try await board.more(cursor)
        XCTAssertEqual(cached.page.flights.map(\.service), ["NEW"])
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
