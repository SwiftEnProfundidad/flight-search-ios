import XCTest

final class BoardLaunchTests: XCTestCase {
    @MainActor
    func testLaunchOffersFlightSearch() {
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)"]
        app.launch()

        XCTAssertTrue(app.textFields["flightQuery"].waitForExistence(timeout: 4), "The launch screen needs a flight search field")
        XCTAssertTrue(app.navigationBars["Search flights"].exists)
    }
}
