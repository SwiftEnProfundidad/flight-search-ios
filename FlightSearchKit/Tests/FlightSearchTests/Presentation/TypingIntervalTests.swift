import FlightDomain
import FlightPresentation
import XCTest

@MainActor
final class TypingIntervalTests: XCTestCase {
    func testDebounceSendsOnlySettledInput() async throws {
        let recorder = TimedRepository()
        let model = SearchBoard(search: FindFlights(repository: recorder), paging: PagingDouble())
        let edits = ["M", "Ma", "Mad"].map { model.edit($0) }
        let lastEdit = ContinuousClock.now
        for edit in edits { await edit?.value }
        let events = await recorder.events
        XCTAssertEqual(events.map(\.term), [.prefixes(["mad"])])
        let first = try XCTUnwrap(events.first)
        XCTAssertGreaterThanOrEqual(lastEdit.duration(to: first.time), .milliseconds(299))
    }
}

private actor TimedRepository: FlightRepository {
    struct Event {
        let term: SearchTerm
        let time: ContinuousClock.Instant
    }
    private(set) var events: [Event] = []

    func first(for term: SearchTerm) -> FlightPage {
        events.append(Event(term: term, time: .now))
        return FlightPage(flights: [])
    }
}
