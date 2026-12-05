import Foundation
import XCTest

@MainActor
final class PublicBoardTests: XCTestCase {
    private let liveSearchTimeout: TimeInterval = 20

    func testLiveSearchDisplaysReportedOperation() async throws {
        let flight = try await sampleFromPublisher()
        let board = makeSUT()
        board.search(flight.service)
        try board.openPublishedOccurrence(flight, timeout: liveSearchTimeout)
        board.assertDetails(of: flight)
    }

    func testPublisherSampleSkipsUnsearchableRows() throws {
        let usable = PublisherFixture.record()
        var records: [Any] = [NSNull()]
        for (field, invalid) in [("CHFLTN", ""), ("CHOPER", "12"), ("CHFLTN", "12-7"),
                                 ("CHOPER", " IB "), ("CHFLTN", " 0398 "),
                                 ("CHSTOL", "2025-02-29T12:15:00"), ("CHSTOL", "2026-10-10T25:00:00"),
                                 ("CHLOC1", " "), ("CHLOC1T", ""), ("CHAORD", "?"), ("CHOPERD", "")] {
            var broken = usable
            broken["CHFLTN"] = "9999"
            broken[field] = invalid
            records.append(broken)
        }
        XCTAssertNil(try PublisherFixture.page(records).candidate)
        records.append(usable)
        let report = try XCTUnwrap(PublisherFixture.page(records).candidate)
        XCTAssertEqual(report.service, "IB0398")
        XCTAssertEqual(report.route, "MAD → TLV")
        let departure = try XCTUnwrap(PublisherFixture.page([PublisherFixture.record(direction: "D")]).candidate)
        XCTAssertEqual(departure.route, "TLV → MAD")
    }

    func testPublisherDistinguishesEmptyAndUnrecognizableBoards() async throws {
        let noFlights = try await PublishedPage.firstNavigable { _ in try PublisherFixture.page([]) }
        XCTAssertNil(noFlights)
        let unreadable = PublisherFixture.record(stamp: "unrecognized schedule")
        for pages in [[try PublisherFixture.page([unreadable])], [try PublisherFixture.page([], total: 1)],
                      [try PublisherFixture.page([unreadable], total: 2), try PublisherFixture.page([])]] {
            do {
                _ = try await PublishedPage.firstNavigable { offset in
                    try XCTUnwrap(pages.indices.contains(offset) ? pages[offset] : nil)
                }
                XCTFail("Unusable published records must fail verification")
            } catch {
                XCTAssertEqual((error as? URLError)?.code, .cannotParseResponse)
            }
        }
        let recovered = try await PublishedPage.firstNavigable { offset in
            try PublisherFixture.page(offset == 0 ? [unreadable] : [PublisherFixture.record()], total: 2)
        }
        XCTAssertNotNil(recovered)
    }

    private func sampleFromPublisher() async throws -> PublishedPage.Operation {
        var address = URLComponents()
        address.scheme = "https"
        address.host = "data.gov.il"
        address.path = "/api/3/action/datastore_search"
        address.queryItems = [URLQueryItem(name: "resource_id", value: "e83f763b-b7d7-479e-b172-ae981ddc6de5"),
                              URLQueryItem(name: "limit", value: "10"),
                              URLQueryItem(name: "sort", value: "CHSTOL asc, _id asc")]
        let base = address
        let session = URLSession(configuration: .ephemeral)
        defer { session.finishTasksAndInvalidate() }
        let sample = try await PublishedPage.firstNavigable { offset in
            var page = base
            page.queryItems = (base.queryItems ?? []) + [URLQueryItem(name: "offset", value: String(offset))]
            let (data, response) = try await session.data(from: XCTUnwrap(page.url))
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
            return try PublishedPage(data: data)
        }
        guard let sample else { throw XCTSkip("The public board reports zero flights") }
        return sample
    }
}
