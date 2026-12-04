import XCTest

@MainActor
final class PassengerJourneyTests: XCTestCase {
    private let longAirline = "Iberia Regional Air Nostrum International Passenger Services"

    func testSelectSecondOccurrenceAndReturn() throws {
        let board = makeSUT()
        board.search("IB0398")
        try board.openOccurrence(at: 1)
        XCTAssertEqual(board.value("flightNumber"), "IB0398")
        XCTAssertEqual(board.value("airline"), longAirline)
        XCTAssertTrue(board.value("origin").contains("MAD"))
        XCTAssertTrue(board.value("destination").contains("TLV"))
        XCTAssertTrue(board.value("scheduled").contains("11"))
        XCTAssertTrue(board.value("scheduled").contains("12:15"))
        board.app.navigationBars.buttons.firstMatch.tap()
        XCTAssertTrue(board.rows.element(boundBy: 1).waitForExistence(timeout: PassengerJourney.timeout))
        XCTAssertEqual(board.app.textFields["flightQuery"].value as? String, "IB0398")
    }

    func testLongAirlineAtAccessibilitySize() throws {
        let board = makeSUT(language: "es", accessibilitySize: true)
        XCTAssertTrue(board.app.navigationBars["Buscar vuelos"].waitForExistence(timeout: PassengerJourney.timeout))
        board.search("IB0398")
        try board.openOccurrence(at: 1)
        XCTAssertEqual(board.value("airline"), longAirline)
        let status = board.element("status")
        for _ in 0..<6 where !status.isHittable { board.app.swipeUp() }
        XCTAssertTrue(status.isHittable)
        XCTAssertEqual(board.value("status"), "Aterrizado")
    }

    func testStatusAndScreenUseTheSamePreferredLanguage() throws {
        let board = makeSUT(preferences: ["fr-FR", "es-ES", "en-US"], region: "fr_FR")
        XCTAssertTrue(board.app.navigationBars["Buscar vuelos"].waitForExistence(timeout: PassengerJourney.timeout))
        board.search("IB0398")
        XCTAssertTrue(board.app.staticTexts["Vuelos mostrados: 2 de 2"].waitForExistence(timeout: PassengerJourney.timeout))
        try board.openOccurrence(at: 0)
        XCTAssertEqual(board.value("status"), "Aterrizado")
    }
}
