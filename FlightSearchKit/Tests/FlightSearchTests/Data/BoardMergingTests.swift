import FlightData
import FlightDomain
import XCTest

final class BoardMergingTests: XCTestCase {
    func testMergeSortsUniqueOperationsAndCountsRawRows() async throws {
        let middle = FlightSamples.operation("B")
        let updated = FlightSamples.operation("B", status: "DEPARTED")
        let early = FlightSamples.operation("A", day: "2026-10-09")
        let late = FlightSamples.operation("C", day: "2026-10-11")
        let feed = ScriptedFeed([.success(.init(flights: [middle, early, middle], received: 4, total: 9)),
                                 .success(.init(flights: [late, updated], received: 3, total: 9)),
                                 .success(.init(flights: [], received: 0, total: 9))])
        let board = RecentBoard(feed: feed)
        let first = try await board.first(for: .prefixes(["airport"]))
        XCTAssertEqual(first.flights, [early, middle])
        let second = try await board.more(XCTUnwrap(first.next))
        let joined = first.applying(second)
        XCTAssertEqual(joined.flights, [early, updated, late])
        XCTAssertEqual(joined.total, 9)
        let last = try await board.more(XCTUnwrap(joined.next))
        XCTAssertNil(last.page.next)
        XCTAssertEqual(joined.applying(.replace(first)), first)
        let calls = await feed.requests
        XCTAssertEqual(calls.map(\.offset), [0, 4, 7])
    }
}
