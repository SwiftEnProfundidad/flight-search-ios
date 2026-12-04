import Foundation
import XCTest

@MainActor
final class PublicBoardTests: XCTestCase {
    func testLiveSearchDisplaysReportedOperation() async throws {
        let flight = try await sampleFromPublisher()
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let field = app.textFields["flightQuery"]
        field.tap()
        field.typeText(flight.carrier + flight.number + "\n")
        let first = app.buttons.matching(identifier: "operationRow").firstMatch
        guard first.waitForExistence(timeout: 20) else {
            XCTFail("The shipping app must show a live airport result")
            return
        }
        first.tap()
        let detail = app.descendants(matching: .any)
        XCTAssertEqual(detail["flightNumber"].value as? String, flight.carrier + flight.number)
        for key in ["origin", "destination", "scheduled"] {
            XCTAssertFalse((detail[key].value as? String ?? "").isEmpty, key)
        }
    }

    private func sampleFromPublisher() async throws -> Report {
        var address = URLComponents()
        address.scheme = "https"
        address.host = "data.gov.il"
        address.path = "/api/3/action/datastore_search"
        address.queryItems = [URLQueryItem(name: "resource_id", value: "e83f763b-b7d7-479e-b172-ae981ddc6de5"),
                              URLQueryItem(name: "limit", value: "10"),
                              URLQueryItem(name: "sort", value: "CHSTOL asc, _id asc")]
        let (data, response) = try await URLSession.shared.data(from: XCTUnwrap(address.url))
        let http = try XCTUnwrap(response as? HTTPURLResponse)
        XCTAssertEqual(http.statusCode, 200, "The public board must be available for the live check")
        let board = try JSONDecoder().decode(PublishedBoard.self, from: data)
        return try XCTUnwrap(board.result.records.first { !$0.carrier.isEmpty && !$0.number.isEmpty })
    }

    private struct Report: Decodable {
        let carrier: String
        let number: String
        enum CodingKeys: String, CodingKey { case carrier = "CHOPER", number = "CHFLTN" }
    }

    private struct PublishedBoard: Decodable {
        struct Page: Decodable { let records: [Report] }
        let result: Page
    }
}
