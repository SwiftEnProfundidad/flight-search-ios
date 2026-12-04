import FlightData
import FlightDomain
import Foundation
import XCTest

final class BoardEndpointTests: XCTestCase {
    func testKeywordAndServiceRequestsReachThePublishedDataset() throws {
        let endpoint = BoardEndpoint()
        let words = try endpoint.url(for: .prefixes(["madrid", "iberia"]), offset: 50)
        let items = try queryItems(words)
        XCTAssertEqual(words.host, "data.gov.il")
        XCTAssertEqual(words.path, "/api/3/action/datastore_search")
        XCTAssertEqual(items["resource_id"], "e83f763b-b7d7-479e-b172-ae981ddc6de5")
        XCTAssertEqual(items["q"], "madrid:* & iberia:*")
        XCTAssertEqual(items["plain"], "false")
        XCTAssertEqual(items["offset"], "50")
        XCTAssertEqual(items["limit"], "50")
        XCTAssertEqual(items["sort"], "CHSTOL asc, _id asc")
        XCTAssertNil(items["filters"])

        let service = try queryItems(endpoint.url(for: .service(carrier: "IB", number: "0398A"), offset: 0))
        let encoded = try XCTUnwrap(service["filters"])
        XCTAssertEqual(try JSONDecoder().decode([String: String].self, from: Data(encoded.utf8)),
                       ["CHOPER": "IB", "CHFLTN": "0398A"])
        XCTAssertNil(service["q"])
    }

    private func queryItems(_ url: URL) throws -> [String: String] {
        let components = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false))
        return Dictionary(uniqueKeysWithValues: (components.queryItems ?? []).compactMap { item in
            item.value.map { (item.name, $0) }
        })
    }
}
