import FlightDomain
import Foundation

public actor RecentBoard: FlightRepository, FlightPaging {
    private struct SavedPage {
        let sequence: UInt64
        let page: FlightPage
    }

    private struct Entry {
        let edition: UUID
        let deadline: Duration
        let first: SavedPage
        var pages: [Int: SavedPage] = [:]
    }

    private let feed: any BoardFeed
    private let now: @Sendable () -> Duration
    private var sequence: UInt64 = 0
    private let lifetime = Duration.seconds(180)
    private var entries: [SearchTerm: Entry] = [:]

    public init(feed: any BoardFeed, now: (@Sendable () -> Duration)? = nil) {
        self.feed = feed
        let origin = ContinuousClock.now
        self.now = now ?? { origin.duration(to: .now) }
    }

    public func first(for term: SearchTerm) async throws -> FlightPage {
        try Task.checkCancellation()
        if let entry = validEntry(for: term) { return entry.first.page }
        let request = nextSequence()
        let batch = try await fetch(term, offset: 0)
        if let latest = entries[term], latest.first.sequence > request {
            if now() < latest.deadline { return latest.first.page }
            return try await first(for: term)
        }
        let edition = UUID()
        let page = batch.page(for: term, offset: 0, edition: edition)
        entries[term] = Entry(edition: edition, deadline: now() + lifetime, first: SavedPage(sequence: request, page: page))
        return page
    }

    public func more(_ cursor: PageCursor) async throws -> PageChange {
        try Task.checkCancellation()
        guard let entry = validEntry(for: cursor.term), entry.edition == cursor.edition else {
            return .replace(try await first(for: cursor.term))
        }
        if let cached = entry.pages[cursor.offset] { return .append(cached.page) }
        let request = nextSequence()
        let batch = try await fetch(cursor.term, offset: cursor.offset)
        guard validEntry(for: cursor.term)?.edition == cursor.edition else {
            return .replace(try await first(for: cursor.term))
        }
        if let latest = entries[cursor.term]?.pages[cursor.offset], latest.sequence > request { return .append(latest.page) }
        if batch.total < cursor.offset + batch.received {
            entries[cursor.term] = nil
            return .replace(try await first(for: cursor.term))
        }
        let page = batch.page(for: cursor.term, offset: cursor.offset, edition: cursor.edition)
        entries[cursor.term]?.pages[cursor.offset] = SavedPage(sequence: request, page: page)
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
        guard let entry = entries[term], now() < entry.deadline else { return nil }
        return entry
    }
}
