import Foundation
import os
import XCTest

final class PendingCalls<Input: Sendable, Output: Sendable>: Sendable {
    struct Call: Sendable {
        let input: Input
        fileprivate let reply: CheckedContinuation<Output, any Error>

        func succeed(_ value: Output) { reply.resume(returning: value) }
        func fail(_ error: any Error) { reply.resume(throwing: error) }
    }

    private struct Slot: Sendable {
        let arrived = XCTestExpectation(description: "Request arrived")
        let call = OSAllocatedUnfairLock(initialState: Optional<Call>.none)
        let cancelled = OSAllocatedUnfairLock(initialState: false)
    }

    private let slots: [Slot]
    private let issued = OSAllocatedUnfairLock(initialState: 0)
    var count: Int { issued.withLock { $0 } }

    init(_ capacity: Int) { slots = (0..<capacity).map { _ in Slot() } }

    func send(_ input: Input) async throws -> Output {
        let index = issued.withLock { index in
            defer { index += 1 }
            return index
        }
        guard slots.indices.contains(index) else { throw URLError(.resourceUnavailable) }
        let slot = slots[index]
        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { reply in
                slot.call.withLock { $0 = Call(input: input, reply: reply) }
                slot.arrived.fulfill()
            }
        } onCancel: { slot.cancelled.withLock { $0 = true } }
    }

    func request(_ index: Int) async throws -> Call {
        let slot = slots[index]
        let result = await XCTWaiter.fulfillment(of: [slot.arrived], timeout: 3)
        guard result == .completed else { throw URLError(.timedOut) }
        return try XCTUnwrap(slot.call.withLock { $0 })
    }

    func wasCancelled(_ index: Int) -> Bool { slots[index].cancelled.withLock { $0 } }
}

extension XCTestCase {
    func makePendingCalls<Input: Sendable, Output: Sendable>(_ capacity: Int, file: StaticString = #filePath,
                                                              line: UInt = #line) -> PendingCalls<Input, Output> {
        let calls = PendingCalls<Input, Output>(capacity)
        trackForMemoryLeaks(calls, file: file, line: line)
        return calls
    }
}
