import FlightData
import FlightDomain
import Foundation
import XCTest

final class BoardContinuationTests: XCTestCase {
    private let city = SearchTerm.prefixes(["barcelona"])

    func testDeepContinuationComparesEveryPreviouslyAcceptedPageInOrder() async throws {
        let flights = ["A", "B", "C", "D"].map { FlightSamples.operation($0) }
        let prefix = Array(flights.prefix(3))
        var changed = prefix
        changed[1] = FlightSamples.operation("B", status: "LANDED")
        let unchangedPage = BoardBatch(flights: [flights[3]], received: 1, total: 4, precedingIDs: prefix.map(\.id))
        let changedPage = BoardBatch(flights: [flights[3]], received: 1, total: 4, precedingFlights: changed)
        for (last, expected, offsets) in [(unchangedPage, flights, [0, 1, 2, 3]),
                                          (changedPage, changed + [flights[3]], [0, 1, 2, 3, 0])] {
            let earlier = prefix.map { BoardBatch(flights: [$0], received: 1, total: 4) }
            let refreshed = BoardBatch(flights: changed + [flights[3]], received: 4, total: 4)
            let replies = (earlier + [last, refreshed]).map { Result<BoardBatch, URLError>.success($0) }
            let (board, feed, _) = makeSUT(replies: replies)
            var visible = try await board.first(for: city)
            while let next = visible.next { visible = visible.applying(try await board.more(next)) }
            XCTAssertEqual(visible.flights, expected)
            await assertOffsets(offsets, from: feed)
        }
    }

    func testShrinkingBoardReplacesIncompatiblePages() async throws {
        let visible = (1...50).map { "FL\($0)" }
        let fresh = Array(visible.dropLast())
        let (sut, feed, _) = makeSUT(replies: [.success(.sample(visible, total: 51)), .success(.sample([], total: 49)),
                                               .success(.sample(fresh))])
        let previous = try await sut.first(for: city)
        let cursor = try XCTUnwrap(previous.next)
        let change = try await sut.more(cursor)
        let replacement = FlightPage(flights: fresh.map { FlightSamples.operation($0) })
        XCTAssertEqual(change, .replace(replacement))
        XCTAssertEqual(previous.applying(change), replacement)
        let cached = try await sut.first(for: city)
        XCTAssertEqual(cached, replacement)
        await assertOffsets([0, 50, 0], from: feed)
    }

    func testRemovingAnEarlierFlightReplacesShiftedPages() async throws {
        let initial = BoardBatch.sample(["A", "B"], total: 3)
        let renewed = BoardBatch.sample(["B", "C"])
        let grown = BoardBatch.sample(["C"], total: 5)
        for (middle, shifted) in [([BoardBatch](), BoardBatch.sample([], total: 2)),
                                  ([grown], .sample(["E"], total: 4))] {
            let (sut, feed, _) = makeSUT(replies: ([initial] + middle + [shifted, renewed]).map { .success($0) })
            var visible = try await sut.first(for: city)
            for _ in middle {
                let more = try await sut.more(XCTUnwrap(visible.next))
                visible = visible.applying(more)
            }
            let change = try await sut.more(XCTUnwrap(visible.next))
            let replacement = FlightPage(flights: renewed.flights)
            XCTAssertEqual(change, .replace(replacement))
            XCTAssertEqual(visible.applying(change), replacement)
            let cached = try await sut.first(for: city)
            XCTAssertEqual(cached, replacement)
            await assertOffsets(middle.isEmpty ? [0, 2, 0] : [0, 2, 3, 0], from: feed)
        }
    }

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
        let cursor = try await feed.nextCursor(on: sut, for: term, first: .sample(["FIRST"], total: 3))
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
