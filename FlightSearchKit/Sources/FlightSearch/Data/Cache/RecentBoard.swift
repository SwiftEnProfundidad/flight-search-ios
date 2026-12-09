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
        var first: FlightPage
        let firstFlights: [FlightOperation]
        var anchor: BoardBatch
        var deliveredEnd: Int
        var reportedTotal: Int
        var pages: [Int: SavedPage] = [:]

        init(edition: UUID, first: FlightPage, batch: BoardBatch) {
            self.edition = edition
            self.first = first
            firstFlights = batch.flights
            anchor = batch
            deliveredEnd = batch.received
            reportedTotal = first.total
        }

        func prefixChanged(in batch: BoardBatch, before offset: Int) -> Bool {
            guard batch.precedingFlights != nil || batch.precedingIDs != nil else { return false }
            let earlier = pages.filter { $0.key < offset }.sorted { $0.key < $1.key }
            let visible = firstFlights + earlier.flatMap(\.value.orderedFlights)
            if let prefix = batch.precedingFlights { return prefix != visible }
            return batch.precedingIDs != visible.map(\.id)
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
        let term = try input.publisherQuery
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
        entries.insert(Entry(edition: edition, first: page, batch: batch), for: term, until: now() + lifetime)
        firstReaders[term]?.lastSuccess = request
        return page
    }

    public func more(_ cursor: PageCursor) async throws -> PageChange {
        try Task.checkCancellation()
        let term = try cursor.term.publisherQuery
        guard let entry = validEntry(for: term), entry.edition == cursor.edition else {
            return .replace(try await first(for: term))
        }
        guard cursor.offset >= 0 else { throw URLError(.badURL) }
        if let snapshot = entry.anchor.snapshot, !snapshot.checksForChanges {
            let batch = snapshot.batch(at: cursor.offset)
            return .append(batch.page(for: term, offset: cursor.offset, edition: entry.edition))
        }
        if let cached = entry.pages[cursor.offset] {
            if let snapshot = entry.anchor.snapshot {
                return .append(snapshot.batch(at: cursor.offset).page(for: term, offset: cursor.offset, edition: entry.edition))
            }
            return .append(cached.page)
        }
        let request = nextSequence()
        let anchor = entry.anchor
        let batch = try await fetch(term, offset: cursor.offset, continuing: anchor)
        guard let current = validEntry(for: term), current.edition == cursor.edition else {
            return .replace(try await first(for: term))
        }
        let latest = current.pages[cursor.offset]
        if current.anchor.snapshot?.revision != anchor.snapshot?.revision { return try await more(cursor) }
        if let latest, latest.sequence > request { return .append(latest.page) }
        let page = batch.page(for: term, offset: cursor.offset, edition: cursor.edition)
        if let previous = anchor.snapshot, let fresh = batch.snapshot, fresh.revision != previous.revision {
            let end = max(cursor.offset, current.deliveredEnd)
            if fresh.rows.count < previous.rows.count || !previous.rows.prefix(end).elementsEqual(fresh.rows.prefix(end)) {
                let edition = UUID()
                let first = fresh.batch(at: 0)
                let replacement = first.page(for: term, offset: 0, edition: edition)
                entries.insert(Entry(edition: edition, first: replacement, batch: first), for: term, until: now() + lifetime)
                firstReaders[term]?.lastSuccess = request
                return .replace(replacement)
            }
            current.anchor = fresh.batch(at: 0)
            current.first = current.anchor.page(for: term, offset: 0, edition: current.edition)
        }
        let conflictingPage = latest.map { $0.orderedFlights != batch.flights || $0.page.next != page.next } ?? false
        if batch.total < current.reportedTotal || batch.total < cursor.offset + batch.received ||
            current.prefixChanged(in: batch, before: cursor.offset) || conflictingPage {
            entries.removeValue(for: term)
            return .replace(try await first(for: term))
        }
        current.reportedTotal = batch.total
        current.deliveredEnd = max(current.deliveredEnd, cursor.offset + batch.received)
        current.pages[cursor.offset] = SavedPage(sequence: request, page: page, orderedFlights: batch.flights)
        return .append(page)
    }

    private func nextSequence() -> UInt64 {
        sequence += 1
        return sequence
    }

    private func fetch(_ term: SearchTerm, offset: Int, continuing edition: BoardBatch? = nil) async throws -> BoardBatch {
        do {
            let batch = if let edition {
                try await feed.read(term, offset: offset, continuing: edition)
            } else {
                try await feed.open(term)
            }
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
