import FlightDomain
import XCTest

final class SearchTermTests: XCTestCase {
    func testQueriesUseBoardSearchSemantics() {
        XCTAssertEqual(SearchTerm.parse(" Barc "), .prefixes(["barc"]))
        XCTAssertEqual(SearchTerm.parse(" Madrid,  Iberia "), .prefixes(["madrid", "iberia"]))
        XCTAssertEqual(SearchTerm.parse("ib 0398"), .service(carrier: "IB", number: "0398"))
    }
    func testSeparateServiceNumbersWithoutLosingZeros() {
        XCTAssertEqual(SearchTerm.parse("u2 004a"), .service(carrier: "U2", number: "004A"))
        XCTAssertEqual(SearchTerm.parse("BAW0398"), .service(carrier: "BAW", number: "0398"))
        XCTAssertEqual(SearchTerm.parse("iB0398"), .service(carrier: "IB", number: "0398"))
        XCTAssertEqual(SearchTerm.parse("IB 12345"), .prefixes(["ib", "12345"]))
        XCTAssertEqual(SearchTerm.parse("Rio"), .prefixes(["rio"]))
        XCTAssertEqual(SearchTerm.parse("12 048"), .prefixes(["12", "048"]))
    }
}
