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

@MainActor
private struct PassengerJourney {
    static let longAirline = "Iberia Regional Air Nostrum International Passenger Services"
    static let timeout: TimeInterval = 5
    let app = XCUIApplication()
    var rows: XCUIElementQuery { app.buttons.matching(identifier: "operationRow") }

    init(language: String = "en", accessibilitySize: Bool = false) {
        app.launchArguments = ["-AppleLanguages", "(" + language + ")", "-AppleLocale", language == "es" ? "es_ES" : "en_US"]
        if accessibilitySize {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launch()
    }

    func search(_ text: String) {
        let field = app.textFields["flightQuery"]
        field.tap()
        field.typeText(text + "\n")
    }

    func openSecondOccurrence() throws {
        let row = rows.element(boundBy: 1)
        guard row.waitForExistence(timeout: Self.timeout) else {
            XCTFail("The search must list both reported occurrences")
            throw NSError(domain: "PassengerJourney", code: 1)
        }
        if !row.isHittable { app.swipeUp() }
        row.tap()
        XCTAssertTrue(element("flightNumber").waitForExistence(timeout: Self.timeout))
    }

    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    func value(_ identifier: String) -> String { element(identifier).value as? String ?? "" }
}
