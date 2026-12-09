import XCTest

@MainActor
final class PassengerRecoveryTests: XCTestCase {
    func testPassengerRetriesSearchAndLaterPage() {
        let board = makeSUT(preferences: ["en"], region: "en_US", simulateOutage: true)
        board.search("TLV")
        let retry = board.app.buttons["Try again"]
        guard retry.waitForExistence(timeout: PassengerJourney.timeout) else {
            return XCTFail("The passenger needs a retry action when search fails")
        }
        retry.tap()
        let count = board.element("resultCount")
        XCTAssertTrue(count.waitForExistence(timeout: PassengerJourney.timeout))
        XCTAssertEqual(count.label, "Flights shown: 2 of 3")
        board.app.buttons["Load more flights"].tap()
        let retryMore = board.app.buttons["Retry loading more"]
        XCTAssertTrue(retryMore.waitForExistence(timeout: PassengerJourney.timeout))
        XCTAssertEqual(board.rows.count, 2)
        retryMore.tap()
        XCTAssertTrue(board.app.staticTexts["Flights shown: 3 of 3"].waitForExistence(timeout: PassengerJourney.timeout))
        XCTAssertEqual(board.rows.count, 3)
        XCTAssertFalse(board.app.buttons["Load more flights"].exists)
    }

    func testUnmatchedQueryExplainsTheEmptyList() {
        let board = makeSUT()
        board.search("NoSuchAirport")
        XCTAssertTrue(board.app.staticTexts["No matching flights"].waitForExistence(timeout: PassengerJourney.timeout),
                      "An empty search needs a visible explanation")
        XCTAssertEqual(board.rows.count, 0)
    }
}
