import FlightDomain
import XCTest

final class FlightOperationTests: XCTestCase {
    func testDatedOccurrencesAndOppositeDirectionsHaveTheirOwnIdentity() {
        let first = FlightSamples.operation()
        let nextDay = FlightSamples.operation(day: "2026-10-11")
        let outbound = FlightSamples.operation(direction: .departure)
        XCTAssertEqual(Set([first.id, nextDay.id, outbound.id]).count, 3)
        XCTAssertEqual(first.id, FlightSamples.operation(status: "LANDED").id)
        XCTAssertEqual([first.origin.code, first.destination.code], ["MAD", "TLV"])
    }

    func testDepartureWithoutOptionalFields() {
        let flight = FlightSamples.operation(direction: .departure)
        XCTAssertEqual([flight.origin.code, flight.destination.code], ["TLV", "MAD"])
        XCTAssertNil(flight.terminal)
        XCTAssertNil(flight.status)
    }
}
