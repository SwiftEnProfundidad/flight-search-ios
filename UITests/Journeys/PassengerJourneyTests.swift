import XCTest

@MainActor
final class PassengerJourneyTests: XCTestCase {
    func testSelectSecondOccurrenceAndReturn() throws {
        let board = PassengerJourney()
        board.search("IB0398")
        try board.openSecondOccurrence()
        XCTAssertEqual(board.value("flightNumber"), "IB0398")
        XCTAssertEqual(board.value("airline"), PassengerJourney.longAirline)
        XCTAssertTrue(board.value("origin").contains("MAD"))
        XCTAssertTrue(board.value("destination").contains("TLV"))
        XCTAssertTrue(board.value("scheduled").contains("11"))
        XCTAssertTrue(board.value("scheduled").contains("12:15"))
        board.app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(board.rows.element(boundBy: 1).waitForExistence(timeout: PassengerJourney.timeout))
        XCTAssertEqual(board.app.textFields["flightQuery"].value as? String, "IB0398")
    }

    func testLongAirlineAtAccessibilitySize() throws {
        let board = PassengerJourney(language: "es", accessibilitySize: true)
        XCTAssertTrue(board.app.navigationBars["Buscar vuelos"].waitForExistence(timeout: PassengerJourney.timeout))
        board.search("IB0398")
        try board.openSecondOccurrence()
        XCTAssertEqual(board.value("airline"), PassengerJourney.longAirline)
        let status = board.element("status")
        for _ in 0..<6 where !status.isHittable { board.app.swipeUp() }
        XCTAssertTrue(status.isHittable)
        XCTAssertEqual(board.value("status"), "Aterrizado")
    }
}
