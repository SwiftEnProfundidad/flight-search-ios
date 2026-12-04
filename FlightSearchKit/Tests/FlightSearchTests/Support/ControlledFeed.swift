import FlightData
import FlightDomain

struct ControlledFeed: BoardFeed {
    let calls: PendingCalls<ScriptedFeed.Request, BoardBatch>

    init(_ capacity: Int) { calls = PendingCalls(capacity) }

    func read(_ term: SearchTerm, offset: Int) async throws -> BoardBatch {
        try await calls.send(.init(term: term, offset: offset))
    }
}
