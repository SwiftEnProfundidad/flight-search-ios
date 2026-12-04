import FlightDomain
import FlightPresentation
import Foundation
import XCTest

@MainActor
final class BrowseMoreTests: XCTestCase {
    @MainActor private struct Board {
        let model: SearchBoard
        let calls: PendingCalls<PageCursor, PageChange>
        let first: FlightPage

        init(attempts: Int) async throws {
            let calls = PendingCalls<PageCursor, PageChange>(attempts)
            self.calls = calls
            let cursor = PageCursor(term: .prefixes(["mad"]), offset: 1, edition: UUID())
            let initial = FlightPage(flights: [FlightSamples.operation("MAD1")], total: 2, next: cursor)
            first = initial
            let repository = SearchDouble { term in
                term == cursor.term ? initial : FlightPage(flights: [FlightSamples.operation("ROM1")])
            }
            model = SearchBoard(search: FindFlights(repository: repository), paging: PagingDouble(next: calls.send),
                                wait: { _ in })
            await model.edit("mad")?.value
        }
    }

    private let finalPage = FlightPage(flights: [FlightSamples.operation("MAD2")], total: 2)

    func testDoubleTapLoadsOneContinuation() async throws {
        let board = try await Board(attempts: 1)
        let more = try XCTUnwrap(board.model.loadMore())
        XCTAssertNil(board.model.loadMore())
        XCTAssertEqual(board.model.footer, .loading)
        try await board.calls.request(0).succeed(.append(finalPage))
        await more.value
        XCTAssertEqual(board.model.phase, .matches(board.first.applying(.append(finalPage))))
        XCTAssertNil(board.model.loadMore())
        XCTAssertEqual(board.calls.count, 1)
    }

    func testFailedContinuationPreservesRowsAndRetries() async throws {
        let board = try await Board(attempts: 2)
        let more = try XCTUnwrap(board.model.loadMore())
        let failed = try await board.calls.request(0)
        failed.fail(URLError(.timedOut))
        await more.value
        XCTAssertEqual(board.model.phase, .matches(board.first))
        XCTAssertEqual(board.model.footer, .retry)
        let retried = try XCTUnwrap(board.model.loadMore())
        let second = try await board.calls.request(1)
        XCTAssertEqual(second.input, failed.input)
        second.succeed(.append(finalPage))
        await retried.value
        XCTAssertEqual(board.model.footer, .ready)
        XCTAssertEqual(board.model.phase, .matches(board.first.applying(.append(finalPage))))
    }

    func testChangingCityInvalidatesContinuation() async throws {
        let board = try await Board(attempts: 1)
        let more = try XCTUnwrap(board.model.loadMore())
        let previous = try await board.calls.request(0)
        await board.model.edit("rom")?.value
        XCTAssertTrue(board.calls.wasCancelled(0))
        previous.succeed(.append(finalPage))
        await more.value
        XCTAssertEqual(board.model.phase, .matches(FlightPage(flights: [FlightSamples.operation("ROM1")])))
    }
}
