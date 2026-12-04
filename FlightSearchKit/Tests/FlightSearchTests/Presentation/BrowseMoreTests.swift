import FlightDomain
import FlightPresentation
import Foundation
import XCTest

@MainActor
final class BrowseMoreTests: XCTestCase {
    private struct Fixture {
        let sut: SearchBoard
        let calls: PendingCalls<PageCursor, PageChange>
        let first: FlightPage
    }

    private func makeSUT(pageAttempts: Int, file: StaticString = #filePath, line: UInt = #line) async throws -> Fixture {
        let calls: PendingCalls<PageCursor, PageChange> = makePendingCalls(pageAttempts, file: file, line: line)
        let cursor = PageCursor(term: .prefixes(["mad"]), offset: 1, edition: UUID())
        let first = FlightPage(flights: [FlightSamples.operation("MAD1")], total: 2, next: cursor)
        let repository = SearchDouble { term in
            term == cursor.term ? first : FlightPage(flights: [FlightSamples.operation("ROM1")])
        }
        let sut = makeSUT(searching: repository, paging: PagingDouble(next: calls.send), file: file, line: line)
        await sut.edit("mad")?.value
        return Fixture(sut: sut, calls: calls, first: first)
    }

    private let finalPage = FlightPage(flights: [FlightSamples.operation("MAD2")], total: 2)

    func testCancellingCurrentContinuationAllowsRetry() async throws {
        let board = try await makeSUT(pageAttempts: 2)
        let task = try XCTUnwrap(board.sut.loadMore())
        let pending = try await board.calls.request(0)
        task.cancel()
        pending.succeed(.append(finalPage))
        await task.value
        XCTAssertEqual(board.sut.phase, .matches(board.first))
        XCTAssertEqual(board.sut.footer, .ready)
        let retry = try XCTUnwrap(board.sut.loadMore())
        let next = try await board.calls.request(1)
        XCTAssertEqual(next.input, pending.input)
        next.succeed(.append(finalPage))
        await retry.value
        XCTAssertEqual(board.sut.phase, .matches(board.first.applying(.append(finalPage))))
    }

    func testDoubleTapLoadsOneContinuation() async throws {
        let board = try await makeSUT(pageAttempts: 1)
        let more = try XCTUnwrap(board.sut.loadMore())
        XCTAssertNil(board.sut.loadMore())
        XCTAssertEqual(board.sut.footer, .loading)
        try await board.calls.request(0).succeed(.append(finalPage))
        await more.value
        XCTAssertEqual(board.sut.phase, .matches(board.first.applying(.append(finalPage))))
        XCTAssertNil(board.sut.loadMore())
        XCTAssertEqual(board.calls.count, 1)
    }

    func testFailedContinuationPreservesRowsAndRetries() async throws {
        let board = try await makeSUT(pageAttempts: 2)
        let more = try XCTUnwrap(board.sut.loadMore())
        let failed = try await board.calls.request(0)
        failed.fail(URLError(.timedOut))
        await more.value
        XCTAssertEqual(board.sut.phase, .matches(board.first))
        XCTAssertEqual(board.sut.footer, .retry)
        let retried = try XCTUnwrap(board.sut.loadMore())
        let second = try await board.calls.request(1)
        XCTAssertEqual(second.input, failed.input)
        second.succeed(.append(finalPage))
        await retried.value
        XCTAssertEqual(board.sut.footer, .ready)
        XCTAssertEqual(board.sut.phase, .matches(board.first.applying(.append(finalPage))))
    }

    func testChangingCityInvalidatesContinuation() async throws {
        let board = try await makeSUT(pageAttempts: 1)
        let more = try XCTUnwrap(board.sut.loadMore())
        let previous = try await board.calls.request(0)
        await board.sut.edit("rom")?.value
        XCTAssertTrue(board.calls.wasCancelled(0))
        previous.succeed(.append(finalPage))
        await more.value
        XCTAssertEqual(board.sut.phase, .matches(FlightPage(flights: [FlightSamples.operation("ROM1")])))
    }
}
