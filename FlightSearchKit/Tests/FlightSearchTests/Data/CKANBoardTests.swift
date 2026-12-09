import FlightData
import FlightDomain
import Foundation
import XCTest

final class CKANBoardTests: XCTestCase {
    func testDirectPrefixesUseTheSameSpellingForLookupAndMatching() throws {
        let endpoint = BoardEndpoint()
        let expected = try endpoint.url(for: .prefixes(["mad"]), offset: 0)
        for words in [["MAD"], ["Mád"], ["MAD", "TLV"]] {
            XCTAssertEqual(try endpoint.url(for: .prefixes(words), offset: 0), expected)
        }
    }

    func testReadsUsableOperationsAndCountsAllRawRows() async throws {
        let valid = Self.arrival
        let departure = valid.replacingOccurrences(of: "\"A\"", with: "\"D\"")
            .replacingOccurrences(of: "\"3\"", with: "null")
            .replacingOccurrences(of: "\"LANDED\"", with: "\" \"")
        let skipped = valid.replacingOccurrences(of: "\"A\"", with: "\"?\"")
        let body = """
        {"success":true,"result":{"total":19,"records":[\(valid),\(departure),\(skipped),{}]}}
        """
        let page = try await makeSUT(body: Data(body.utf8)).read(.prefixes(["madrid"]), offset: 0)
        XCTAssertEqual(page.received, 4)
        XCTAssertEqual(page.total, 19)
        XCTAssertEqual(page.flights, [FlightSamples.operation("IB0398", terminal: "3", status: "LANDED"),
                                     FlightSamples.operation("IB0398", direction: .departure)])
    }

    func testRejectsHTTPFailureInvalidEnvelopeAndMalformedJSON() async {
        let valid = #"{"success":true,"result":{"total":0,"records":[]}}"#
        let refused = #"{"success":false,"result":{"total":0,"records":[]}}"#
        let cases: [(String, Int, (any Error) -> Bool)] = [
            (valid, 503, { ($0 as? URLError)?.code == .badServerResponse }),
            (refused, 200, { ($0 as? URLError)?.code == .cannotParseResponse }),
            ("{", 200, { $0 is DecodingError })
        ]
        for (body, status, matches) in cases {
            do {
                _ = try await makeSUT(body: Data(body.utf8), status: status).read(.prefixes(["mad"]), offset: 0)
                XCTFail("Accepted invalid board response with HTTP \(status)")
            } catch {
                XCTAssertTrue(matches(error), "Unexpected error for HTTP \(status): \(error)")
            }
        }
    }

    private static let arrival = """
    {"CHOPER":" IB ","CHFLTN":"0398","CHOPERD":"Iberia","CHAORD":"A",
     "CHLOC1":"MAD","CHLOC1T":"Madrid","CHSTOL":"2026-10-10T12:15:00","CHTERM":"3","CHRMINE":"LANDED"}
    """

    func testNumericAndUnexpectedOptionalTerminalsKeepTheFlight() async throws {
        let cases: [(Any, String?)] = [(3, "3"), ("T4S", "T4S"), (NSNull(), nil), ([String: String](), nil)]
        for (wire, expected) in cases {
            let flight = try await arrival(changing: "CHTERM", to: wire)
            XCTAssertEqual(flight.terminal, expected)
        }
    }

    func testUnreadableOptionalStatusKeepsTheFlight() async throws {
        for wire: Any? in [42, [String: String](), [Int](), false, NSNull(), nil] {
            let flight = try await arrival(changing: "CHRMINE", to: wire)
            XCTAssertEqual(flight, FlightSamples.operation("IB0398", terminal: "3"))
        }
    }

    private func arrival(changing field: String, to value: Any?,
                         file: StaticString = #filePath, line: UInt = #line) async throws -> FlightOperation {
        let template = try JSONSerialization.jsonObject(with: Data(Self.arrival.utf8))
        var record = try XCTUnwrap(template as? [String: Any], file: file, line: line)
        record[field] = value
        let result: [String: Any] = ["total": 1, "records": [record]]
        let body = try JSONSerialization.data(withJSONObject: ["success": true, "result": result])
        let batch = try await makeSUT(body: body).read(.service(carrier: "IB", number: "0398"), offset: 0)
        XCTAssertEqual(batch.received, 1, file: file, line: line)
        return try XCTUnwrap(batch.flights.first, "Valid flight disappeared for \(field) = \(String(describing: value))",
                             file: file, line: line)
    }

    private func makeSUT(body: Data, status: Int = 200) -> CKANBoard {
        CKANBoard { url in
            let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: status,
                                                        httpVersion: nil, headerFields: nil))
            return (body, response)
        }
    }
}
