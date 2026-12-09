import FlightDomain
import Foundation

public actor CKANBoard: BoardFeed {
    public typealias Load = @Sendable (URL) async throws -> (Data, URLResponse)

    private let load: Load
    private let endpoint = BoardEndpoint()
    private let pageSize: Int
    private let origin = ContinuousClock.now
    private var editions = ExpiringCache<SearchTerm, BoardSnapshot>()
    private var latest: (request: UInt64, publication: Publication)?
    private var sequence: UInt64 = 0

    public init(pageSize: Int = 50, load: @escaping Load) {
        precondition(pageSize > 0)
        self.pageSize = pageSize
        self.load = load
    }

    public init(session: URLSession) {
        self.init { try await session.data(from: $0) }
    }

    public func open(_ term: SearchTerm) async throws -> BoardBatch {
        try await acquire(term.publisherQuery, offset: 0)
    }

    public func read(_ term: SearchTerm, offset: Int) async throws -> BoardBatch {
        try Task.checkCancellation()
        guard offset >= 0 else { throw URLError(.badURL) }
        let query = try term.publisherQuery
        if let edition = editions.value(for: query, at: origin.duration(to: .now)) {
            return edition.batch(at: offset)
        }
        return try await acquire(query, offset: offset)
    }

    public func read(_ term: SearchTerm, offset: Int, continuing edition: BoardBatch) async throws -> BoardBatch {
        try Task.checkCancellation()
        let query = try term.publisherQuery
        guard offset >= 0, let snapshot = edition.snapshot, snapshot.query == query else { throw URLError(.badURL) }
        if snapshot.checksForChanges {
            let current = try await currentPublication()
            if current.revision != snapshot.revision {
                return try makeSnapshot(current, for: query).batch(at: offset)
            }
        }
        return snapshot.batch(at: offset)
    }

    private func acquire(_ query: SearchTerm, offset: Int) async throws -> BoardBatch {
        let fetched = try await currentPublication()
        try Task.checkCancellation()
        let current = latest?.publication ?? fetched
        let now = origin.duration(to: .now)
        let snapshot: BoardSnapshot
        if let saved = editions.value(for: query, at: now), saved.revision == current.revision {
            snapshot = saved
        } else {
            snapshot = try makeSnapshot(current, for: query)
        }
        editions.insert(snapshot, for: query, until: origin.duration(to: .now) + .seconds(180))
        return snapshot.batch(at: offset)
    }

    private func makeSnapshot(_ publication: Publication, for query: SearchTerm) throws -> BoardSnapshot {
        var rows: [FlightOperation?] = []
        for record in publication.flights {
            try Task.checkCancellation()
            if record.matches(query) { rows.append(record.flight) }
        }
        return BoardSnapshot(query: query, revision: publication.revision, rows: rows, pageSize: pageSize)
    }

    private func currentPublication() async throws -> Publication {
        try Task.checkCancellation()
        sequence += 1
        let request = sequence
        let publication: Publication
        if let previous = latest?.publication,
           try await aggregate(Revision.self, at: endpoint.revisionURL()).value == previous.revision {
            publication = previous
        } else {
            publication = try await aggregate(Publication.self, at: endpoint.snapshotURL())
        }
        try Task.checkCancellation()
        if let latest, latest.request > request { return latest.publication }
        latest = (request, publication)
        return publication
    }

    private func aggregate<T: Decodable>(_ type: T.Type, at url: URL) async throws -> T {
        try Task.checkCancellation()
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await load(url)
        } catch {
            try Task.checkCancellation()
            throw error
        }
        try Task.checkCancellation()
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let envelope = try JSONDecoder().decode(Envelope<T>.self, from: data)
        guard envelope.success, envelope.result.records.count == 1, let row = envelope.result.records.first else {
            throw URLError(.cannotParseResponse)
        }
        return row
    }

    private struct Envelope<T: Decodable>: Decodable {
        struct Result: Decodable { let records: [T] }
        let success: Bool
        let result: Result
    }

    private struct Revision: Decodable {
        let value: String
        enum CodingKeys: String, CodingKey { case revision }
        init(from decoder: any Decoder) throws {
            let fields = try decoder.container(keyedBy: CodingKeys.self)
            value = try fields.decodeNil(forKey: .revision) ? "" : fields.decode(String.self, forKey: .revision)
        }
    }

    private struct Publication: Decodable {
        let flights: [BoardRecord]
        let revision: String
        enum CodingKeys: String, CodingKey { case flights, total }

        init(from decoder: any Decoder) throws {
            revision = try Revision(from: decoder).value
            let fields = try decoder.container(keyedBy: CodingKeys.self)
            let total = try fields.decodeNil(forKey: .total) ? 0 : fields.decode(Int.self, forKey: .total)
            if try fields.decodeNil(forKey: .flights) {
                flights = []
            } else if let text = try? fields.decode(String.self, forKey: .flights) {
                flights = try JSONDecoder().decode([BoardRecord].self, from: Data(text.utf8))
            } else {
                flights = try fields.decode([BoardRecord].self, forKey: .flights)
            }
            guard flights.count == total, flights.isEmpty || !revision.isEmpty else { throw URLError(.cannotParseResponse) }
        }
    }
}
