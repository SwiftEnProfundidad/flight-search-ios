import FlightData
import FlightDomain
import Foundation
import XCTest

final class CKANBoardTests: XCTestCase {
    func testAirportWordSearchIncludesRowsMissedByThePublisherTokenizer() async throws {
        let source = EditionPublisher([1, 2, 3])
        let sut = makeSUT(publisher: source, pageSize: 1)
        for (prefixes, expected) in [(["kennedy"], ["IB1", "IB2"]), (["IB", "Kénnedy"], ["IB1", "IB2"]),
                                     (["kenn", "york"], ["IB1"]), (["jfk"], ["IB1"]), (["unknown"], [])] {
            let term = SearchTerm.prefixes(prefixes)
            let first = try await sut.open(term)
            var services = first.flights.map(\.service)
            for offset in 1..<max(1, first.total) {
                let page = try await sut.read(term, offset: offset)
                services += page.flights.map(\.service)
            }
            XCTAssertEqual(services, expected, prefixes.description)
        }
    }

    func testDirectPrefixesUseTheSameSpellingForLookupAndMatching() throws {
        let endpoint = BoardEndpoint()
        let expected = try endpoint.url(for: .prefixes(["mad"]), offset: 0)
        for words in [["MAD"], ["Mád"], ["MAD", "TLV"]] {
            XCTAssertEqual(try endpoint.url(for: .prefixes(words), offset: 0), expected)
        }
    }

    func testCappedSearchUsesOneCompletePublicationDespiteIdenticalFileHashes() async throws {
        let publisher = ReviewPublisher(numbers: [1, 2, 3], cap: 2, nextPublication: [2, 3, 4])
        let feed = makeSUT(publisher: publisher)
        let page = try await feed.read(.prefixes(["mad"]), offset: 0)
        XCTAssertEqual(page.flights.map(\.service), ["IB2", "IB3", "IB4"])
    }

    func testAtomicPublicationPreservesExactServiceKeysAndEmptyBoards() async throws {
        let publisher = ReviewPublisher(numbers: [1, 2, 1, 1], cap: 1)
        await publisher.updateFirst("CHOPER", to: " IB ")
        let feed = makeSUT(publisher: publisher, pageSize: 1)
        let page = try await feed.read(.service(carrier: "IB", number: "1"), offset: 1)
        XCTAssertEqual(page.total, 2)
        XCTAssertEqual(page.flights.map(\.service), ["IB1"])

        let empty = ReviewPublisher(numbers: [1, 2, 3], cap: 2, nextPublication: [])
        let other = makeSUT(publisher: empty)
        let cleared = try await other.read(.prefixes(["mad"]), offset: 0)
        XCTAssertEqual(cleared.total, 0)
        XCTAssertTrue(cleared.flights.isEmpty)
    }

    func testRejectsInconsistentPublisherCountBeforeFiltering() async throws {
        let publisher = ReviewPublisher(numbers: Array(1...51), totalOnExpandedRead: 49)
        let board = makeSUT(feed: makeSUT(publisher: publisher))
        let term = SearchTerm.prefixes(["mad"])
        do {
            _ = try await board.first(for: term)
            XCTFail("51 records cannot belong to a reported total of 49")
        } catch { XCTAssertEqual((error as? URLError)?.code, .cannotParseResponse) }
        await publisher.replace(with: [52])
        let fresh = try await board.first(for: term)
        XCTAssertEqual(fresh.flights.map(\.service), ["IB52"])
    }

    func testKeywordMatchesOnlyPassengerSearchFields() async throws {
        let arrival = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(Self.arrival.utf8)) as? [String: String])
        var second = arrival
        second["CHFLTN"] = "512"
        second["CHLOC1D"] = "Landed Harbour"
        second["CHLOC1T"] = "Another City"
        second["CHLOC1TH"] = "פריס"
        let body = try JSONSerialization.data(withJSONObject: [
            "success": true, "result": ["records": [["total": 2, "revision": "v1", "flights": [arrival, second]]]]
        ])
        for (words, expected) in [(["landed"], ["IB512"]), (["ib", "landed"], ["IB512"]),
                                  (["mad", "iber"], ["IB0398", "IB512"]), (["landed", "city"], ["IB512"]),
                                  (["unlisted"], []), (["039"], ["IB0398"]), (["פרי"], ["IB512"])] {
            let batch = try await makeSUT(body: body).read(.prefixes(words), offset: 0)
            XCTAssertEqual(batch.flights.map(\.service), expected, words.description)
            XCTAssertEqual(batch.total, expected.count, words.description)
        }
    }

    func testCountsMatchesBeyondTheFirstCandidatePage() async throws {
        for cap in [20, 100] {
            let source = CandidateBoard(cap: cap)
            let sut = makeSUT(publisher: source)
            let batch = try await sut.read(.prefixes(["final"]), offset: 0)
            XCTAssertEqual(batch.flights.map(\.service), ["IB51"])
            XCTAssertEqual(batch.total, 1)
            XCTAssertEqual(batch.received, 1)
        }
    }

    func testUnavailableCappedSnapshotCanBeRetried() async throws {
        let source = CandidateBoard(cap: 20, failSnapshotOnce: true)
        let sut = makeSUT(feed: makeSUT(publisher: source))
        let term = SearchTerm.prefixes(["final"])
        do {
            _ = try await sut.first(for: term)
            XCTFail("A partial result cannot be cached as one publication")
        } catch { XCTAssertEqual((error as? URLError)?.code, .resourceUnavailable) }
        let fresh = try await sut.first(for: term)
        XCTAssertEqual(fresh.flights.map(\.service), ["IB51"])
    }

    private actor CandidateBoard: TestPublisher {
        let cap: Int
        var failSnapshotOnce: Bool
        init(cap: Int, failSnapshotOnce: Bool = false) {
            self.cap = cap
            self.failSnapshotOnce = failSnapshotOnce
        }

        func load(_ url: URL) throws -> (Data, URLResponse) {
            let result: [String: Any]
            let rows = (1...51).map { ["CHOPER": "IB", "CHFLTN": String($0), "CHOPERD": "Iberia", "CHAORD": "D",
                                       "CHLOC1": "MAD", "CHLOC1T": $0 == 51 ? "Final Harbour" : "Madrid",
                                       "CHSTOL": "2026-10-10T12:15:00", "CHRMINE": "FINAL"] }
            if url.lastPathComponent == "datastore_search_sql" {
                if failSnapshotOnce {
                    failSnapshotOnce = false
                    throw URLError(.resourceUnavailable)
                }
                let json = try JSONSerialization.data(withJSONObject: rows)
                result = ["records": [["flights": String(decoding: json, as: UTF8.self), "total": rows.count, "revision": "v1"]]]
            } else {
                let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
                let offset = try XCTUnwrap(items.first { $0.name == "offset" }?.value.flatMap(Int.init))
                let limit = try XCTUnwrap(items.first { $0.name == "limit" }?.value.flatMap(Int.init))
                result = ["records": Array(rows.dropFirst(offset).prefix(min(limit, cap))), "total": rows.count]
            }
            let data = try JSONSerialization.data(withJSONObject: ["success": true, "result": result])
            return (data, try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)))
        }
    }

    func testReadsUsableOperationsAndCountsAllRawRows() async throws {
        let valid = Self.arrival
        let departure = valid.replacingOccurrences(of: "\"A\"", with: "\"D\"")
            .replacingOccurrences(of: "\"3\"", with: "null")
            .replacingOccurrences(of: "\"LANDED\"", with: "\" \"")
        let skipped = valid.replacingOccurrences(of: "\"A\"", with: "\"?\"")
        let body = """
        {"success":true,"result":{"records":[{"total":4,"revision":"v1","flights":[\(valid),\(departure),\(skipped),{}]}]}}
        """
        let page = try await makeSUT(body: Data(body.utf8)).read(.prefixes(["tlv"]), offset: 0)
        XCTAssertEqual(page.received, 4)
        XCTAssertEqual(page.total, 4)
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
        let result: [String: Any] = ["records": [["total": 1, "revision": "v1", "flights": [record]]]]
        let body = try JSONSerialization.data(withJSONObject: ["success": true, "result": result])
        let batch = try await makeSUT(body: body, file: file, line: line).read(.service(carrier: " IB ", number: "0398"), offset: 0)
        XCTAssertEqual(batch.received, 1, file: file, line: line)
        return try XCTUnwrap(batch.flights.first, "Valid flight disappeared for \(field) = \(String(describing: value))",
                             file: file, line: line)
    }

    private func makeSUT(publisher: some TestPublisher, pageSize: Int = 50,
                         file: StaticString = #filePath, line: UInt = #line) -> CKANBoard {
        trackForMemoryLeaks(publisher, file: file, line: line)
        return makeSUT(pageSize: pageSize, file: file, line: line, load: publisher.load)
    }

    private func makeSUT(pageSize: Int = 50, file: StaticString = #filePath, line: UInt = #line,
                         load: @escaping CKANBoard.Load) -> CKANBoard {
        let sut = CKANBoard(pageSize: pageSize, load: load)
        trackForMemoryLeaks(sut, file: file, line: line)
        return sut
    }

    private func makeSUT(body: Data, status: Int = 200, file: StaticString = #filePath, line: UInt = #line) -> CKANBoard {
        makeSUT(file: file, line: line) { url in
            let response = try XCTUnwrap(HTTPURLResponse(url: url, statusCode: status,
                                                        httpVersion: nil, headerFields: nil))
            return (body, response)
        }
    }
}

private protocol TestPublisher: Actor {
    func load(_ url: URL) async throws -> (Data, URLResponse)
}

private actor EditionPublisher: TestPublisher {
    private var numbers: [Int]
    private var landed = false
    private var offline = false
    private var version = 1
    private(set) var transferred = 0
    private(set) var revisionsRead = 0

    init(_ numbers: [Int]) { self.numbers = numbers }
    func setOffline(_ value: Bool) { offline = value }
    func publish(_ numbers: [Int], landed: Bool = false) {
        self.numbers = numbers
        self.landed = landed
        version += 1
    }

    func load(_ url: URL) throws -> (Data, URLResponse) {
        guard !offline else { throw URLError(.notConnectedToInternet) }
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ key: String) -> String { items.first { $0.name == key }?.value ?? "" }
        let rows = numbers.map { number in
            ["CHOPER": "IB", "CHFLTN": String(number), "CHOPERD": "Madrid Airways", "CHAORD": "D",
             "CHLOC1": number == 1 ? "JFK" : "MAD", "CHLOC1T": number == 1 ? "New York" : "Madrid",
             "CHLOC1D": number == 1 ? "NEW YORK - J.F.KENNEDY" : (number == 2 ? "Kennedy Field" : "Barajas"),
             "CHSTOL": "2026-10-10T12:15:00", "CHRMINE": landed ? "LANDED" : "NOT FINAL"]
        }
        let result: [String: Any]
        if url.lastPathComponent == "datastore_search_sql" {
            var aggregate: [String: Any] = ["revision": "\(version)-\(numbers.first ?? 0)", "total": rows.count]
            if value("sql").contains(" AS flights") {
                aggregate["flights"] = rows
                transferred += rows.count
            } else {
                revisionsRead += 1
            }
            result = ["records": [aggregate]]
        } else {
            let query = value("q")
            var candidates = rows
            if query.contains("kenn") { candidates = rows.filter { $0["CHLOC1D"] == "Kennedy Field" } }
            let slice = candidates.dropFirst(Int(value("offset")) ?? 0).prefix(Int(value("limit")) ?? 50)
            transferred += slice.count
            result = ["total": candidates.count, "records": Array(slice)]
        }
        let data = try JSONSerialization.data(withJSONObject: ["success": true, "result": result])
        return (data, try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)))
    }
}

private actor ReviewPublisher: TestPublisher {
    private(set) var urls: [URL] = []
    private var numbers: [Int]
    private let cap: Int
    private var nextPublication: [Int]?
    private let totalOnExpandedRead: Int?
    private var updatedFields: [String: String] = [:]
    private var revision = 1

    init(numbers: [Int], cap: Int = 1000, nextPublication: [Int]? = nil, totalOnExpandedRead: Int? = nil) {
        self.numbers = numbers
        self.cap = cap
        self.nextPublication = nextPublication
        self.totalOnExpandedRead = totalOnExpandedRead
    }

    func replace(with numbers: [Int]) {
        self.numbers = numbers
        revision += 1
    }
    func updateFirst(_ field: String, to value: String) {
        updatedFields[field] = value
        revision += 1
    }

    func load(_ url: URL) throws -> (Data, URLResponse) {
        urls.append(url)
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func number(_ name: String) -> Int { Int(items.first { $0.name == name }?.value ?? "") ?? 0 }
        let offset = number("offset")
        let limit = number("limit")
        if (offset > 0 || url.lastPathComponent == "datastore_search_sql"), let nextPublication {
            numbers = nextPublication
            self.nextPublication = nil
        }
        let rows = numbers.enumerated().map { index, number in
            var row = ["CHOPER": "IB", "CHFLTN": String(number), "CHOPERD": "Iberia", "CHAORD": "D",
                       "CHLOC1": "MAD", "CHLOC1T": "Madrid", "CHSTOL": "2026-10-10T12:15:00",
                       "CHRMINE": "NOT FINAL", "CHTERM": "1"]
            if index == 0 { row.merge(updatedFields) { _, latest in latest } }
            return row
        }
        let result: [String: Any]
        switch url.lastPathComponent {
        case "resource_show": result = ["hash": "same-file"]
        case "datastore_search_sql":
            let json = try JSONSerialization.data(withJSONObject: rows)
            let flights: Any = rows.isEmpty ? NSNull() : String(decoding: json, as: UTF8.self) as Any
            var aggregate: [String: Any] = ["revision": String(revision)]
            if items.first(where: { $0.name == "sql" })?.value?.contains(" AS flights") == true {
                aggregate["flights"] = flights
                aggregate["total"] = rows.count == 51 ? totalOnExpandedRead ?? rows.count : rows.count
            }
            result = ["records": [aggregate]]
        default:
            result = ["total": limit > 50 ? totalOnExpandedRead ?? rows.count : rows.count,
                      "records": Array(rows.dropFirst(offset).prefix(min(limit, cap)))]
        }
        let data = try JSONSerialization.data(withJSONObject: ["success": true, "result": result])
        return (data, try XCTUnwrap(HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)))
    }
}
