import FlightDomain
import Foundation
import XCTest

final class BoardTimeTests: XCTestCase {
    func testCalendarRejectsImpossibleBoardDates() {
        for valid in ["2000-02-29", "2024-02-29"] {
            XCTAssertNotNil(BoardTime(valid + "T23:59:59"), valid)
        }
        for invalid in ["1900-02-29", "2025-02-29", "2026-04-31"] {
            XCTAssertNil(BoardTime(invalid + "T07:15:00"), invalid)
        }
        XCTAssertEqual(BoardTime("1970-01-01T00:00:00")?.date, Date(timeIntervalSince1970: 0))
    }

    func testMalformedClocksAreDiscarded() {
        for stamp in ["", "2026-5-01T08:30:00", "2026-05-01T8:30:00",
                      "2026-05-01T08:30", "2026-05-01T24:00:00", "2026-05-01T08:60:00",
                      "2026-05-01T08:05:60", "2026-05-01T08:30:00Z"] {
            XCTAssertNil(BoardTime(stamp), stamp)
        }
    }
}
