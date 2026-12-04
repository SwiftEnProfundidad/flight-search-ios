import FlightDomain
import Foundation
import XCTest

@MainActor
final class ChangingSearchTests: XCTestCase {
    private let current = FlightPage(flights: [FlightSamples.operation("NEW")])
    private let old = FlightPage(flights: [FlightSamples.operation("OLD")])

    func testCancellingCurrentSearchAllowsRetry() async throws {
        let session = makeSUT(searchRequests: 2)
        let (task, first) = try await session.start("MAD", at: 0)
        task.cancel()
        first.succeed(old)
        await task.value
        XCTAssertEqual(session.sut.phase, .idle)
        XCTAssertEqual(session.sut.query, "MAD")
        let retry = try XCTUnwrap(session.sut.retry())
        try await session.calls.request(1).succeed(current)
        await retry.value
        XCTAssertEqual(session.sut.phase, .matches(current))
    }

    func testSupersededResponsesCannotPublish() async throws {
        for lateFailure in [true, false] {
            let session = makeSUT(searchRequests: 2)
            let (older, first) = try await session.start("MAD", at: 0)
            let (newer, second) = try await session.start("ROM", at: 1)
            XCTAssertTrue(session.calls.wasCancelled(0))
            second.succeed(current)
            await newer.value
            if lateFailure { first.fail(URLError(.timedOut)) } else { first.succeed(old) }
            await older.value
            XCTAssertEqual(session.sut.phase, .matches(current))
        }
    }

    func testReturningToSameTextDoesNotReviveFirstRequest() async throws {
        let session = makeSUT(searchRequests: 3)
        let (firstTask, first) = try await session.start("MAD", at: 0)
        let (middleTask, middle) = try await session.start("ROM", at: 1)
        let (lastTask, last) = try await session.start("MAD", at: 2)
        last.succeed(current)
        await lastTask.value
        middle.fail(URLError(.timedOut))
        first.succeed(old)
        await middleTask.value
        await firstTask.value
        XCTAssertEqual(session.sut.phase, .matches(current))
    }

    func testClearingInvalidatesOutstandingWork() async throws {
        let session = makeSUT(searchRequests: 1)
        let (task, pending) = try await session.start("MAD", at: 0)
        XCTAssertNil(session.sut.edit(""))
        XCTAssertTrue(session.calls.wasCancelled(0))
        pending.succeed(old)
        await task.value
        XCTAssertEqual(session.sut.phase, .idle)
    }
}
