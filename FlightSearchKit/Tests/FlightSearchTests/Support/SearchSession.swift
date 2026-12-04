import FlightDomain
import FlightPresentation
import XCTest

@MainActor
struct SearchSession {
    let calls: PendingCalls<SearchTerm, FlightPage>
    let sut: SearchBoard

    func start(_ text: String, at index: Int) async throws -> (Task<Void, Never>, PendingCalls<SearchTerm, FlightPage>.Call) {
        let task = try XCTUnwrap(sut.edit(text))
        return (task, try await calls.request(index))
    }
}
