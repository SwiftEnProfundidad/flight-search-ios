import FlightDomain
import Foundation

public actor RecentBoard: FlightRepository, FlightPaging {
    private struct SavedPage {
        let sequence: UInt64
        let page: FlightPage
        let orderedFlights: [FlightOperation]
    }

    private final class Entry {
        let edition: UUID
        let first: FlightPage
        var reportedTotal: Int
        var pages: [Int: SavedPage] = [:]

        init(edition: UUID, first: FlightPage) {
            self.edition = edition
            self.first = first
            reportedTotal = first.total
        }
    }

    private struct Readers {
        var count = 0
        var lastSuccess: UInt64 = 0
    }

    private let feed: any BoardFeed
    private let now: @Sendable () -> Duration
    private var sequence: UInt64 = 0
    private let lifetime = Duration.seconds(180)
    private var entries = ExpiringCache<SearchTerm, Entry>()
    private var firstReaders: [SearchTerm: Readers] = [:]

    public init(feed: any BoardFeed, now: (@Sendable () -> Duration)? = nil) {
        self.feed = feed
        let origin = ContinuousClock.now
        self.now = now ?? { origin.duration(to: .now) }
    }

    public func first(for input: SearchTerm) async throws -> FlightPage {
        try Task.checkCancellation()
        let term = input.publisherQuery
        if let entry = validEntry(for: term) { return entry.first }
        let request = nextSequence()
        firstReaders[term, default: Readers()].count += 1
        defer { finishReader(for: term) }
        let batch = try await fetch(term, offset: 0)
        if let latest = firstReaders[term]?.lastSuccess, latest > request {
            return try await first(for: term)
        }
        let edition = UUID()
        let page = batch.page(for: term, offset: 0, edition: edition)
        entries.insert(Entry(edition: edition, first: page), for: term, until: now() + lifetime)
        firstReaders[term]?.lastSuccess = request
        return page
    }

    public func more(_ cursor: PageCursor) async throws -> PageChange {
        try Task.checkCancellation()
        let term = cursor.term.publisherQuery
        guard let entry = validEntry(for: term), entry.edition == cursor.edition else {
            return .replace(try await first(for: term))
        }
        if let cached = entry.pages[cursor.offset] { return .append(cached.page) }
        let request = nextSequence()
        let batch = try await fetch(term, offset: cursor.offset)
        guard let current = validEntry(for: term), current.edition == cursor.edition else {
            return .replace(try await first(for: term))
        }
        let latest = current.pages[cursor.offset]
        if let latest, latest.sequence > request { return .append(latest.page) }
        let page = batch.page(for: term, offset: cursor.offset, edition: cursor.edition)
        let conflictingPage = latest.map { $0.orderedFlights != batch.flights || $0.page.next != page.next } ?? false
        if conflictingPage || batch.total < current.reportedTotal || batch.total < cursor.offset + batch.received {
            entries.removeValue(for: term)
            return .replace(try await first(for: term))
        }
        current.reportedTotal = batch.total
        current.pages[cursor.offset] = SavedPage(sequence: request, page: page, orderedFlights: batch.flights)
        return .append(page)
    }

    private func nextSequence() -> UInt64 {
        sequence += 1
        return sequence
    }

    private func fetch(_ term: SearchTerm, offset: Int) async throws -> BoardBatch {
        do {
            let batch = try await feed.read(term, offset: offset)
            try Task.checkCancellation()
            return batch
        } catch {
            try Task.checkCancellation()
            throw error
        }
    }

    private func validEntry(for term: SearchTerm) -> Entry? {
        entries.value(for: term, at: now())
    }

    private func finishReader(for term: SearchTerm) {
        firstReaders[term]?.count -= 1
        if firstReaders[term]?.count == 0 { firstReaders.removeValue(forKey: term) }
    }
}
