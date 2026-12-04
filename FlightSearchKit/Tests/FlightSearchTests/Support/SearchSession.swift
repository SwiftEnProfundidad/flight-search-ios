import FlightDomain
import FlightPresentation
import XCTest

@MainActor
struct SearchSession {
    let calls: PendingCalls<SearchTerm, FlightPage>
    let model: SearchBoard

    init(capacity: Int) {
        let calls = PendingCalls<SearchTerm, FlightPage>(capacity)
        self.calls = calls
        model = SearchBoard(search: FindFlights(repository: SearchDouble(firstPage: calls.send)), paging: PagingDouble(), wait: { _ in })
    }

    func start(_ text: String, at index: Int) async throws -> (Task<Void, Never>, PendingCalls<SearchTerm, FlightPage>.Call) {
        let task = try XCTUnwrap(model.edit(text))
        return (task, try await calls.request(index))
    }
}
