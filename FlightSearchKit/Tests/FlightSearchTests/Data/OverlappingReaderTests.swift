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
        let cursor = try await feed.nextCursor(on: sut, for: term, first: .sample(["FIRST"], total: 2))
        try await finishNewestFirst(feed: feed, offset: 1) { try await sut.more(cursor).page }
        let cached = try await sut.more(cursor)
        XCTAssertEqual(cached.page.flights.map(\.service), ["NEW"])
    }

    func testConflictingContinuationsInvalidatePreviouslyIssuedCursors() async throws {
        let (sut, feed, _) = makeSUT(pending: 4)
        let cursor = try await feed.nextCursor(on: sut, for: term, first: .sample(["A"], total: 3))
        let older = Task { try await sut.more(cursor) }
        let first = try await feed.calls.request(1)
        let newer = Task { try await sut.more(cursor) }
        let second = try await feed.calls.request(2)
        first.succeed(.sample(["B"], total: 3))
        let accepted = try await older.value
        let staleCursor = try XCTUnwrap(accepted.page.next)
        second.succeed(.sample(["C"], total: 3))
        let refresh = try await feed.calls.request(3)
        XCTAssertEqual(refresh.input.offset, 0)
        refresh.succeed(.sample(["A", "C", "D"]))
        let replacement = try await newer.value
        let current = try await sut.first(for: term)
        XCTAssertEqual(replacement, .replace(current))
        let resumed = try await sut.more(staleCursor)
        XCTAssertEqual(resumed, replacement)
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
        secondCall.succeed(.sample(["NEW"], total: offset + 1))
        _ = try await newer.value
        firstCall.succeed(.sample(["OLD"], total: offset + 1))
        _ = try await older.value
    }
}
