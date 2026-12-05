import Vision
import XCTest

@MainActor
final class PassengerJourneyTests: XCTestCase {
    private let longAirline = "Iberia Regional Air Nostrum International Passenger Services"

    func testSampleSearchHonoursBothServiceFilters() throws {
        let board = makeSUT()
        board.search("IB0412")
        try board.openOccurrence(at: 0)
        XCTAssertEqual(board.value("flightNumber"), "IB0412")
        for service in ["XX0398", "IB398"] {
            let unmatched = makeSUT()
            unmatched.search(service)
            XCTAssertTrue(unmatched.app.staticTexts["No matching flights"].waitForExistence(timeout: PassengerJourney.timeout), service)
            XCTAssertEqual(unmatched.rows.count, 0)
        }
    }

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

    func testPublishedOccurrenceDistinguishesRepeatedFlightNumbers() throws {
        let page = try PublisherFixture.page([PublisherFixture.record(stamp: "2026-10-11T12:15:00")])
        let report = try XCTUnwrap(page.candidate)
        let board = makeSUT()
        board.search(report.carrier + report.number)
        try board.openPublishedOccurrence(report)
        XCTAssertEqual(board.value("airline"), longAirline, "The later occurrence must be opened")
        XCTAssertEqual(board.value("origin"), "Madrid (MAD)")
        XCTAssertEqual(board.value("destination"), "Tel Aviv (TLV)")
        XCTAssertTrue(board.value("scheduled").contains("Oct 11, 2026"))
    }

    func testLongAirlineAtAccessibilitySize() throws {
        let board = makeSUT(language: "es", accessibilitySize: true)
        XCTAssertTrue(board.app.navigationBars["Buscar vuelos"].waitForExistence(timeout: PassengerJourney.timeout))
        board.search("IB0398")
        try board.openOccurrence(at: 1)
        XCTAssertEqual(board.value("airline"), longAirline)
        try assertVisibleName(longAirline, on: board.element("airline"))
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

    private func assertVisibleName(_ expected: String, on field: XCUIElement,
                                   file: StaticString = #filePath, line: UInt = #line) throws {
        let screenshot = field.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = "Airline at maximum Dynamic Type"
        add(attachment)
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["es-ES", "en-US"]
        let image = try XCTUnwrap(screenshot.image.cgImage, file: file, line: line)
        try VNImageRequestHandler(cgImage: image).perform([request])
        let visible = request.results?.compactMap { $0.topCandidates(1).first?.string }.joined(separator: " ") ?? ""
        func letters(_ text: String) -> String { text.lowercased().filter(\.isLetter) }
        XCTAssertTrue(letters(visible).contains(letters(expected)), "Airline text visible on screen: \(visible)", file: file, line: line)
    }
}
