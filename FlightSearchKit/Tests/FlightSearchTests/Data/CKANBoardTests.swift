import FlightData
import FlightDomain
import Foundation
import XCTest

final class CKANBoardTests: XCTestCase {
    func testReadsUsableOperationsAndCountsAllRawRows() async throws {
        let valid = Self.arrival
        let departure = valid.replacingOccurrences(of: "\"A\"", with: "\"D\"")
            .replacingOccurrences(of: "\"3\"", with: "null")
            .replacingOccurrences(of: "\"LANDED\"", with: "\" \"")
        let skipped = valid.replacingOccurrences(of: "\"A\"", with: "\"?\"")
        let body = """
        {"success":true,"result":{"total":19,"records":[\(valid),\(departure),\(skipped),{}]}}
        """
        let page = try await makeSUT(body: body).read(.prefixes(["madrid"]), offset: 0)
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
                _ = try await makeSUT(body: body, status: status).read(.prefixes(["mad"]), offset: 0)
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
        for (wire, expected) in [("3", "3"), ("\"T4S\"", "T4S"), ("null", nil), ("{}", nil)] {
            let record = Self.arrival.replacingOccurrences(of: "\"CHTERM\":\"3\"", with: "\"CHTERM\":" + wire)
            let body = #"{"success":true,"result":{"total":1,"records":["# + record + "]}}"
            let batch = try await makeSUT(body: body).read(.service(carrier: "IB", number: "0398"), offset: 0)
            let flight = try XCTUnwrap(batch.flights.first, "Valid flight disappeared for terminal " + wire)
            XCTAssertEqual(flight.terminal, expected)
        }
    }

    func testUnreadableOptionalStatusKeepsTheFlight() async throws {
        for field in [#"42"#, #"{}"#, #"[]"#, #"false"#, #"null"#, nil] as [String?] {
            let record = Self.arrival.replacingOccurrences(of: #","CHRMINE":"LANDED""#,
                                                          with: field.map { #","CHRMINE":"# + $0 } ?? "")
            let body = #"{"success":true,"result":{"total":1,"records":["# + record + "]}}"
            let batch = try await makeSUT(body: body).read(.service(carrier: "IB", number: "0398"), offset: 0)
            XCTAssertEqual(batch.received, 1)
            XCTAssertEqual(batch.flights, [FlightSamples.operation("IB0398", terminal: "3")], String(describing: field))
        }
    }

    private func makeSUT(body: String, status: Int = 200) -> CKANBoard {
        CKANBoard { url in
            let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: status,
                                                        httpVersion: nil, headerFields: nil))
            return (Data(body.utf8), response)
        }
    }
}
