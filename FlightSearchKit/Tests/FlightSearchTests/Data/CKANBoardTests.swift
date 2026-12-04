import FlightData
import FlightDomain
import Foundation
import XCTest

final class CKANBoardTests: XCTestCase {
    func testReadsUsableOperationsAndCountsAllRawRows() async throws {
        let valid = """
        {"CHOPER":" IB ","CHFLTN":"0398","CHOPERD":"Iberia","CHAORD":"A",
         "CHLOC1":"MAD","CHLOC1T":"Madrid","CHSTOL":"2026-10-10T12:15:00","CHTERM":"3","CHRMINE":"LANDED"}
        """
        let departure = valid.replacingOccurrences(of: "\"A\"", with: "\"D\"")
            .replacingOccurrences(of: "\"3\"", with: "null")
            .replacingOccurrences(of: "\"LANDED\"", with: "\" \"")
        let skipped = valid.replacingOccurrences(of: "\"A\"", with: "\"?\"")
        let body = """
        {"success":true,"result":{"total":19,"records":[\(valid),\(departure),\(skipped),{}]}}
        """
        let page = try await remote(body).read(.prefixes(["madrid"]), offset: 0)
        XCTAssertEqual(page.received, 4)
        XCTAssertEqual(page.total, 19)
        XCTAssertEqual(page.flights, [FlightSamples.operation("IB0398", terminal: "3", status: "LANDED"),
                                     FlightSamples.operation("IB0398", direction: .departure)])
    }

    func testRejectsHTTPFailureInvalidEnvelopeAndMalformedJSON() async {
        for (body, status) in [("{}", 503), (#"{"success":false,"result":{"total":0,"records":[]}}"#, 200), ("{", 200)] {
            do {
                _ = try await remote(body, status: status).read(.prefixes(["mad"]), offset: 0)
                XCTFail("An unavailable board must be retryable")
            } catch {}
        }
    }

    private func remote(_ body: String, status: Int = 200) -> CKANBoard {
        CKANBoard { url in
            let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: status,
                                                        httpVersion: nil, headerFields: nil))
            return (Data(body.utf8), response)
        }
    }
}
