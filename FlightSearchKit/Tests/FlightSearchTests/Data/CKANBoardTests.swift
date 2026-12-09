import FlightData
import FlightDomain
import Foundation
import XCTest

final class CKANBoardTests: XCTestCase {
    func testPublicFeedReportsCancellationAfterALateTransportFailure() async throws {
        let calls = makePendingCalls(3) as PendingCalls<URL, (Data, URLResponse)>
        let feed = makeSUT(load: calls.send)
        let query = SearchTerm.prefixes(["TLV"])
        func assertCancelledOpen(at index: Int) async throws {
            let request = Task { try await feed.open(query) }
            let pending = try await calls.request(index)
            request.cancel()
            pending.fail(URLError(.timedOut))
            do { _ = try await request.value; XCTFail("Expected cancellation") }
            catch { XCTAssertTrue(error is CancellationError, "Received \(error)") }
        }

        try await assertCancelledOpen(at: 0)
        let retry = Task { try await feed.open(query) }
        let next = try await calls.request(1)
        next.succeed(try await EditionPublisher([3, 4]).load(next.input))
        let page = try await retry.value
        XCTAssertEqual(page.total, 2)

        try await assertCancelledOpen(at: 2)
        let cached = try await feed.read(query, offset: 1)
        XCTAssertEqual(cached.flights.map(\.service), ["IB4"])
        XCTAssertEqual(calls.count, 3)
    }

    func testUnsearchableDirectInputCannotOpenTheWholeBoard() async throws {
        let publisher = EditionPublisher([1, 2, 3])
        let feed = makeSUT(publisher: publisher, pageSize: 1)
        let repository = makeSUT(feed: feed)
        let page = try await repository.first(for: .prefixes(["TLV"]))
        XCTAssertEqual(page.total, 3)
        for words in [["---"], [" ", "..."]] {
            let term = SearchTerm.prefixes(words)
            do { _ = try await feed.open(term); XCTFail("Opened a separator-only query") }
            catch { XCTAssertEqual((error as? URLError)?.code, .badURL) }
            do { _ = try await feed.read(term, offset: 1); XCTFail("Continued a separator-only query") }
            catch { XCTAssertEqual((error as? URLError)?.code, .badURL) }
            do { _ = try await repository.first(for: term); XCTFail("Reused the full board") }
            catch { XCTAssertEqual((error as? URLError)?.code, .badURL) }
        }
        let checks = await publisher.revisionsRead
        let traffic = await publisher.transferred
        XCTAssertEqual(checks, 0)
        XCTAssertEqual(traffic, 3)
        let punctuated = try await repository.first(for: .prefixes(["!", "J.F.Kennedy"]))
        XCTAssertEqual(punctuated.flights.map(\.service), ["IB1"])
    }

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

    func testPublicFeedContinuesItsLatestSuccessfulOpen() async throws {
        for term in [SearchTerm.prefixes(["mad"]), .prefixes(["tlv"])] {
            let source = EditionPublisher([1, 2])
            let feed: any BoardFeed = makeSUT(publisher: source, pageSize: 1)
            _ = try await feed.read(term, offset: 0)
            await source.publish([3, 4])
            let first = try await feed.open(term)
            XCTAssertEqual(first.flights.map(\.service), ["IB3"])
            await source.setOffline(true)
            do { _ = try await feed.open(term); XCTFail("An unavailable fresh edition must fail") }
            catch { XCTAssertEqual((error as? URLError)?.code, .notConnectedToInternet) }
            let more = try await feed.read(term, offset: 1)
            XCTAssertEqual(more.flights.map(\.service), ["IB4"])
        }
    }

    func testLateOpenCannotOverwriteNewerPublication() async throws {
        let calls = makePendingCalls(2) as PendingCalls<URL, (Data, URLResponse)>
        let feed = makeSUT(pageSize: 1, load: calls.send)
        let term = SearchTerm.prefixes(["mad"])
        let earlier = Task { try await feed.open(term) }
        let a = try await calls.request(0)
        let later = Task { try await feed.open(term) }
        let b = try await calls.request(1)
        b.succeed(try await EditionPublisher([3, 4]).load(b.input))
        let latest = try await later.value
        a.succeed(try await EditionPublisher([1, 2]).load(a.input))
        let completed = try await earlier.value
        XCTAssertEqual(completed.flights, latest.flights)
        let next = try await feed.read(term, offset: 1)
        XCTAssertEqual(next.flights.map(\.service), ["IB4"])
        XCTAssertEqual(calls.count, 2)
    }

    func testStableBoardTransfersEachFlightOnlyOnce() async throws {
        let source = EditionPublisher(Array(1...151))
        let board = makeSUT(feed: makeSUT(publisher: source, pageSize: 10))
        let term = SearchTerm.prefixes(["tlv"])
        var page = try await board.first(for: term)
        while let cursor = page.next { page = page.applying(try await board.more(cursor)) }
        XCTAssertEqual(Set(page.flights.map(\.service)), Set((1...151).map { "IB\($0)" }))
        let traffic = await source.transferred
        let checks = await source.revisionsRead
        XCTAssertEqual(traffic, 151)
        XCTAssertGreaterThan(checks, 0)
    }

    func testLiveContinuationChecksEarlierDetailsWithAFingerprint() async throws {
        let source = EditionPublisher(Array(1...7))
        let board = makeSUT(feed: makeSUT(publisher: source, pageSize: 2))
        let term = SearchTerm.prefixes(["tlv"])
        let first = try await board.first(for: term)
        let second = first.applying(try await board.more(XCTUnwrap(first.next)))
        await source.publish(Array(1...7), landed: true)
        let change = try await board.more(XCTUnwrap(second.next))
        let current = try await board.first(for: term)
        XCTAssertEqual(change, .replace(current))
        XCTAssertEqual(current.flights.first?.status, "LANDED")
        let oldCursor = try XCTUnwrap(first.next)
        let old = try await board.more(oldCursor)
        XCTAssertEqual(old, .replace(current))
        let checks = await source.revisionsRead
        XCTAssertGreaterThan(checks, 0)
    }

    func testTailGrowthPreservesTheVisibleRowsAndUpdatesEarlierCounts() async throws {
        let publisher = EditionPublisher(Array(1...7))
        let board = makeSUT(feed: makeSUT(publisher: publisher, pageSize: 2))
        let term = SearchTerm.prefixes(["tlv"])
        let first = try await board.first(for: term)
        let cursor = try XCTUnwrap(first.next)
        let second = first.applying(try await board.more(cursor))
        await publisher.publish(Array(1...9))
        let third = second.applying(try await board.more(XCTUnwrap(second.next)))
        XCTAssertEqual(third.flights.map(\.service), (1...6).map { "IB\($0)" })
        XCTAssertEqual(third.total, 9)
        let reopened = try await board.first(for: term)
        XCTAssertEqual(reopened.next, cursor)
        XCTAssertEqual(reopened.total, 9)
        let revisited = reopened.applying(try await board.more(cursor))
        XCTAssertEqual(revisited.flights, second.flights)
        XCTAssertEqual(revisited.total, 9)
    }

    func testDirectPrefixesUseTheSameSpellingForLookupAndMatching() async throws {
        let publisher = ReviewPublisher(numbers: [1, 2, 3])
        let feed = makeSUT(publisher: publisher)
        for prefixes in [["MAD"], ["Mád"], ["MAD", "TLV"], ["mad"]] {
            let result = try await feed.read(.prefixes(prefixes), offset: 0)
            XCTAssertEqual(result.flights.map(\.service), ["IB1", "IB2", "IB3"], prefixes.description)
        }
        let urls = await publisher.urls
        XCTAssertEqual(urls, [try BoardEndpoint().snapshotURL()])
    }

    func testKeywordPagesReuseOneFilteredEditionUntilExpiry() async throws {
        let publisher = ReviewPublisher(numbers: Array(1...151))
        let feed = makeSUT(publisher: publisher)
        let term = SearchTerm.prefixes(["mad"])
        let clock = TestBoardClock()
        let board = makeSUT(feed: feed, clock: clock)
        var page = try await board.first(for: term)
        let initialReads = await publisher.urls.count
        for count in [100, 150, 151] {
            let more = try await board.more(XCTUnwrap(page.next))
            page = page.applying(more)
            XCTAssertEqual(page.flights.count, count)
        }
        let reads = await publisher.urls.count
        XCTAssertEqual(reads, initialReads)
        await publisher.replace(with: [152])
        clock.set(seconds: 180)
        let renewed = try await board.first(for: term)
        XCTAssertEqual(renewed.flights.map(\.service), ["IB152"])

        await publisher.replace(with: Array(1...151))
        _ = try await feed.open(term)
        let directReads = await publisher.urls.count
        let second = try await feed.read(term, offset: 50)
        let third = try await feed.read(term, offset: 100)
        XCTAssertEqual(second.flights.first?.service, "IB51")
        XCTAssertEqual(third.flights.first?.service, "IB101")
        let finalReads = await publisher.urls.count
        XCTAssertEqual(finalReads, directReads)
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

    func testRefreshedStatusAndTerminalReplacePreviouslyVisibleDetails() async throws {
        for (field, value) in [("CHRMINE", "LANDED"), ("CHTERM", "4")] {
            let publisher = ReviewPublisher(numbers: [1, 2, 3])
            let board = makeSUT(feed: makeSUT(publisher: publisher, pageSize: 2))
            let term = SearchTerm.prefixes(["tlv"])
            let initial = try await board.first(for: term)
            await publisher.updateFirst(field, to: value)
            let change = try await board.more(XCTUnwrap(initial.next))
            let cached = try await board.first(for: term)
            XCTAssertEqual(change, .replace(cached))
            let flight = try XCTUnwrap(cached.flights.first)
            XCTAssertEqual(field == "CHTERM" ? flight.terminal : flight.status, value)
        }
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

    func testContinuationRechecksEarlierFlightsWhenTheTotalIsStableOrGrows() async throws {
        for extra in [0, 1] {
            let source = EditionPublisher(Array(100...150))
            let sut = makeSUT(feed: makeSUT(publisher: source))
            let first = try await sut.first(for: .prefixes(["tlv"]))
            await source.publish(Array(101...(151 + extra)))
            let changed = try await sut.more(XCTUnwrap(first.next))
            let fresh = first.applying(changed)
            XCTAssertEqual(fresh.flights.count, 50)
            XCTAssertFalse(fresh.flights.contains { $0.service == "IB100" })
            XCTAssertTrue(fresh.flights.contains { $0.service == "IB150" })
            let cached = try await sut.first(for: .prefixes(["tlv"]))
            XCTAssertEqual(cached, fresh)
            let end = try await sut.more(XCTUnwrap(fresh.next))
            XCTAssertEqual(fresh.applying(end).flights.map(\.service), (101...(151 + extra)).map { "IB\($0)" })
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
