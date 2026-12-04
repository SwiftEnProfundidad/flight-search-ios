import FlightData
import FlightDomain
import Foundation
import os
import XCTest

final class SessionCancellationTests: XCTestCase {
    func testBoardTransportBypassesHTTPCaching() {
        let configuration = URLSessionConfiguration.flightBoard
        XCTAssertNil(configuration.urlCache)
        XCTAssertEqual(configuration.requestCachePolicy, .reloadIgnoringLocalCacheData)
    }

    func testCancellingSearchStopsURLSession() async throws {
        let term = SearchTerm.prefixes([UUID().uuidString.lowercased()])
        let url = try BoardEndpoint().url(for: term, offset: 0)
        let events = TransportWitness()
        HangingTransfer.witnesses.withLock { $0[url] = events }
        defer { HangingTransfer.witnesses.withLock { $0[url] = nil } }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [HangingTransfer.self]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let search = makeSUT(feed: CKANBoard(session: session))

        let deadline: TimeInterval = 3
        let finished = XCTestExpectation(description: "The search caller finished")
        let task = Task {
            defer { finished.fulfill() }
            return try await search.first(for: term)
        }
        guard await XCTWaiter.fulfillment(of: [events.started], timeout: deadline) == .completed else {
            task.cancel()
            return XCTFail("URL loading never started")
        }
        task.cancel()
        guard await XCTWaiter.fulfillment(of: [events.stopped, finished], timeout: deadline) == .completed else {
            return XCTFail("Cancellation did not stop the transfer and finish the caller before the deadline")
        }
        do {
            _ = try await task.value
            XCTFail("The cancelled URLSession request must end")
        } catch { XCTAssertTrue(error is CancellationError) }
    }
}

private struct TransportWitness: Sendable {
    let started = XCTestExpectation(description: "URL loading began")
    let stopped = XCTestExpectation(description: "URL loading was cancelled")
}

private final class HangingTransfer: URLProtocol {
    static let witnesses = OSAllocatedUnfairLock(initialState: [URL: TransportWitness]())

    override class func canInit(with request: URLRequest) -> Bool {
        guard let url = request.url else { return false }
        return witnesses.withLock { $0[url] != nil }
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    private var witness: TransportWitness? {
        request.url.flatMap { url in Self.witnesses.withLock { $0[url] } }
    }

    override func startLoading() { witness?.started.fulfill() }
    override func stopLoading() { witness?.stopped.fulfill() }
}
