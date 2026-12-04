import XCTest

@MainActor
struct PassengerJourney {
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
