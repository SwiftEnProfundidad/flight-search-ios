import XCTest
import FlightData
import FlightDomain

struct ControlledFeed: BoardFeed {
    let calls: PendingCalls<ScriptedFeed.Request, BoardBatch>

    init(_ capacity: Int) { calls = PendingCalls(capacity) }

    func read(_ term: SearchTerm, offset: Int) async throws -> BoardBatch {
        try await calls.send(.init(term: term, offset: offset))
    }

    func nextCursor(on sut: RecentBoard, for term: SearchTerm, first batch: BoardBatch,
                    file: StaticString = #filePath, line: UInt = #line) async throws -> PageCursor {
        let first = Task { try await sut.first(for: term) }
        let request = try await calls.request(0)
        XCTAssertEqual(request.input, .init(term: term, offset: 0), file: file, line: line)
        request.succeed(batch)
        let page = try await first.value
        return try XCTUnwrap(page.next, file: file, line: line)
    }
}
