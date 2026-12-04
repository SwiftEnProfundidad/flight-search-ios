import Foundation
import XCTest

@MainActor
final class PublicBoardTests: XCTestCase {
    func testLiveSearchDisplaysReportedOperation() async throws {
        let flight = try await sampleFromPublisher()
        let board = makeSUT()
        board.search(flight.carrier + flight.number)
        try board.openOccurrence(at: 0, timeout: 20)
        XCTAssertEqual(board.value("flightNumber"), flight.carrier + flight.number)
        for key in ["origin", "destination", "scheduled"] {
            XCTAssertFalse(board.value(key).isEmpty, key)
        }
    }

    func testPublisherSampleSkipsUnsearchableRows() throws {
        let usable = ["CHOPER": "IB", "CHFLTN": "0398", "CHOPERD": "Iberia", "CHAORD": "A",
                      "CHLOC1": "MAD", "CHLOC1T": "Madrid", "CHSTOL": "2024-02-29T12:15:00"]
        var records: [Any] = [NSNull()]
        for (field, invalid) in [("CHFLTN", ""), ("CHOPER", "12"), ("CHFLTN", "12-7"),
                                 ("CHSTOL", "2025-02-29T12:15:00"), ("CHSTOL", "2026-10-10T25:00:00"),
                                 ("CHLOC1", " "), ("CHLOC1T", ""), ("CHAORD", "?"), ("CHOPERD", "")] {
            var broken = usable
            broken["CHFLTN"] = "9999"
            broken[field] = invalid
            records.append(broken)
        }
        let invalid = try JSONSerialization.data(withJSONObject: ["success": true, "result": ["records": records]])
        XCTAssertNil(try candidate(in: invalid))
        records.append(usable)
        let mixed = try JSONSerialization.data(withJSONObject: ["success": true, "result": ["records": records]])
        let report = try XCTUnwrap(candidate(in: mixed))
        XCTAssertEqual(report.carrier + report.number, "IB0398")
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
        return try XCTUnwrap(candidate(in: data))
    }

    private func candidate(in data: Data) throws -> Report? {
        let board = try JSONDecoder().decode(PublishedBoard.self, from: data)
        return board.result.records.first { !$0.carrier.isEmpty && !$0.number.isEmpty }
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
