import FlightData
import FlightDomain
import Foundation
import os

struct TestBoardClock: Sendable {
    private let elapsed = OSAllocatedUnfairLock(initialState: Duration.zero)
    func now() -> Duration { elapsed.withLock { $0 } }
    func set(seconds: Int) { elapsed.withLock { $0 = .seconds(seconds) } }
}

actor ScriptedFeed: BoardFeed {
    struct Request: Equatable, Sendable {
        let term: SearchTerm
        let offset: Int
    }

    private var replies: [Result<BoardBatch, URLError>]
    private(set) var requests: [Request] = []

    init(_ replies: [Result<BoardBatch, URLError>]) { self.replies = replies }

    func read(_ term: SearchTerm, offset: Int) throws -> BoardBatch {
        requests.append(Request(term: term, offset: offset))
        guard !replies.isEmpty else { throw URLError(.resourceUnavailable) }
        return try replies.removeFirst().get()
    }
}

extension BoardBatch {
    static func sample(_ services: [String], total: Int? = nil, raw: Int? = nil) -> Self {
        Self(flights: services.map { FlightSamples.operation($0) },
             received: raw ?? services.count, total: total ?? services.count)
    }
}
