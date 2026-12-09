import XCTest

@MainActor
struct PassengerJourney {
    static let timeout: TimeInterval = 5
    let app: XCUIApplication
    var rows: XCUIElementQuery { app.buttons.matching(identifier: "operationRow") }

    func search(_ text: String) {
        let field = app.textFields["flightQuery"]
        field.tap()
        field.typeText(text + "\n")
    }

    func openOccurrence(at index: Int, timeout: TimeInterval = Self.timeout,
                        file: StaticString = #filePath, line: UInt = #line) throws {
        try open(rows.element(boundBy: index), description: "row \(index)", timeout: timeout, file: file, line: line)
    }

    func openPublishedOccurrence(_ flight: PublishedPage.Operation, timeout: TimeInterval = Self.timeout,
                                 file: StaticString = #filePath, line: UInt = #line) throws {
        let match = NSPredicate(format: "label CONTAINS %@ AND label CONTAINS %@ AND label CONTAINS %@",
                                flight.service, flight.route, flight.scheduled)
        try open(rows.matching(match).firstMatch, description: "\(flight.service), \(flight.route), \(flight.scheduled)",
                 timeout: timeout, file: file, line: line)
    }

    func assertDetails(of flight: PublishedPage.Operation, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(value("flightNumber"), flight.service, "Published service", file: file, line: line)
        XCTAssertEqual(value("origin"), flight.origin.displayName, "Published origin", file: file, line: line)
        XCTAssertEqual(value("destination"), flight.destination.displayName, "Published destination", file: file, line: line)
        XCTAssertEqual(value("scheduled"), flight.scheduled, "Published scheduled time", file: file, line: line)
    }

    private func open(_ row: XCUIElement, description: String, timeout: TimeInterval,
                      file: StaticString, line: UInt) throws {
        guard row.waitForExistence(timeout: timeout) else {
            XCTFail("Missing flight: \(description). Visible rows: \(rows.allElementsBoundByIndex.map(\.label))",
                    file: file, line: line)
            throw JourneyError.missingFlight
        }
        if !row.isHittable { app.swipeUp() }
        row.tap()
        XCTAssertTrue(element("flightNumber").waitForExistence(timeout: Self.timeout), file: file, line: line)
    }

    func element(_ identifier: String) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    func value(_ identifier: String) -> String { element(identifier).value as? String ?? "" }

    private enum JourneyError: Error { case missingFlight }
}

extension XCTestCase {
    @MainActor
    func makeSUT(language: String = "en", accessibilitySize: Bool = false) -> PassengerJourney {
        makeSUT(preferences: [language], region: language == "es" ? "es_ES" : "en_US", accessibilitySize: accessibilitySize)
    }

    @MainActor
    func makeSUT(preferences: [String], region: String, accessibilitySize: Bool = false,
                 simulateOutage: Bool = false) -> PassengerJourney {
        let app = XCUIApplication()
        let languages = "(" + preferences.joined(separator: ",") + ")"
        app.launchArguments = ["-AppleLanguages", languages, "-AppleLocale", region]
        if simulateOutage { app.launchArguments.append("-SimulateBoardOutage") }
        if accessibilitySize {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launch()
        return PassengerJourney(app: app)
    }
}
