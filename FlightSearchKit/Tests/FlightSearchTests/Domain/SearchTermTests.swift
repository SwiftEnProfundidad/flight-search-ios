import FlightDomain
import XCTest

final class SearchTermTests: XCTestCase {
    func testQueriesUseBoardSearchSemantics() {
        XCTAssertEqual(SearchTerm.parse(" Barc "), .prefixes(["barc"]))
        XCTAssertEqual(SearchTerm.parse(" Madrid,  Iberia "), .prefixes(["madrid", "iberia"]))
        XCTAssertEqual(SearchTerm.parse("ib 0398"), .service(carrier: "IB", number: "0398"))
    }
}
