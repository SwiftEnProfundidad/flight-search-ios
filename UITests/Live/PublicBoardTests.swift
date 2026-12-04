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
        let invalid = try JSONSerialization.data(withJSONObject: ["success": true, "result": ["records": records, "total": records.count]])
        XCTAssertNil(try PublishedPage(data: invalid).candidate)
        records.append(usable)
        let mixed = try JSONSerialization.data(withJSONObject: ["success": true, "result": ["records": records, "total": records.count]])
        let report = try XCTUnwrap(PublishedPage(data: mixed).candidate)
        XCTAssertEqual(report.carrier + report.number, "IB0398")
    }

    private func sampleFromPublisher() async throws -> PublishedPage.Service {
        var address = URLComponents()
        address.scheme = "https"
        address.host = "data.gov.il"
        address.path = "/api/3/action/datastore_search"
        address.queryItems = [URLQueryItem(name: "resource_id", value: "e83f763b-b7d7-479e-b172-ae981ddc6de5"),
                              URLQueryItem(name: "limit", value: "10"),
                              URLQueryItem(name: "sort", value: "CHSTOL asc, _id asc")]
        let settings = address.queryItems ?? []
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        var offset = 0
        repeat {
            address.queryItems = settings + [URLQueryItem(name: "offset", value: String(offset))]
            let (data, response) = try await session.data(from: XCTUnwrap(address.url))
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            let page = try PublishedPage(data: data)
            if let found = page.candidate { return found }
            offset += page.count
            if page.count == 0 || offset >= page.total { break }
        } while true
        throw XCTSkip("The public board contains no navigable service")
    }
}
