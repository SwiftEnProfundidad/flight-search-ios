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
        let row = rows.element(boundBy: index)
        guard row.waitForExistence(timeout: timeout) else {
            XCTFail("Missing flight at index \(index)", file: file, line: line)
            throw JourneyError.missingFlight
        }
        if !row.isHittable { app.swipeUp() }
        row.tap()
        XCTAssertTrue(element("flightNumber").waitForExistence(timeout: Self.timeout), file: file, line: line)
    }

    func openPublishedOccurrence(_ flight: PublishedPage.Service, timeout: TimeInterval = Self.timeout,
                                 file: StaticString = #filePath, line: UInt = #line) throws {
        try openOccurrence(at: 0, timeout: timeout, file: file, line: line)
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
    func makeSUT(preferences: [String], region: String, accessibilitySize: Bool = false) -> PassengerJourney {
        let app = XCUIApplication()
        let languages = "(" + preferences.joined(separator: ",") + ")"
        app.launchArguments = ["-AppleLanguages", languages, "-AppleLocale", region]
        if accessibilitySize {
            app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]
        }
        app.launch()
        return PassengerJourney(app: app)
    }
}
