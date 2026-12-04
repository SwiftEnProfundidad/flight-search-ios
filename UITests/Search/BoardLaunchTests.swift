import XCTest

final class BoardLaunchTests: XCTestCase {
    @MainActor
    func testLaunchOffersFlightSearch() {
        let app = makeSUT().app

        XCTAssertTrue(app.textFields["flightQuery"].waitForExistence(timeout: PassengerJourney.timeout), "The launch screen needs a flight search field")
        XCTAssertTrue(app.navigationBars["Search flights"].exists)
    }
}
