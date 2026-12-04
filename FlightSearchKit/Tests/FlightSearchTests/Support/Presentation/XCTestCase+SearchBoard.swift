import FlightApplication
import FlightDomain
import FlightPresentation
import XCTest

extension XCTestCase {
    @MainActor
    func makeSUT(searching repository: some FlightRepository, paging: any FlightPaging = PagingDouble(),
                 wait: @escaping @Sendable (Duration) async throws -> Void = { _ in },
                 file: StaticString = #filePath, line: UInt = #line) -> SearchBoard {
        let sut = SearchBoard(search: FindFlights(repository: repository), loadNext: LoadNextFlights(paging: paging), wait: wait)
        trackForMemoryLeaks(sut, file: file, line: line)
        return sut
    }

    @MainActor
    func makeSUT(searchRequests capacity: Int, wait: @escaping @Sendable (Duration) async throws -> Void = { _ in },
                 file: StaticString = #filePath, line: UInt = #line) -> SearchSession {
        let calls: PendingCalls<SearchTerm, FlightPage> = makePendingCalls(capacity, file: file, line: line)
        let sut = makeSUT(searching: SearchDouble(firstPage: calls.send), wait: wait, file: file, line: line)
        return SearchSession(calls: calls, sut: sut)
    }
}
