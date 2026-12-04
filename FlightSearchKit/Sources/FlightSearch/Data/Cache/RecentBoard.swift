import FlightDomain

public actor RecentBoard: FlightRepository {
    private struct Entry {
        let deadline: Duration
        let first: FlightPage
    }

    private let feed: any BoardFeed
    private let now: @Sendable () -> Duration
    private let lifetime = Duration.seconds(180)
    private var entries: [SearchTerm: Entry] = [:]

    public init(feed: any BoardFeed, now: (@Sendable () -> Duration)? = nil) {
        self.feed = feed
        let origin = ContinuousClock.now
        self.now = now ?? { origin.duration(to: .now) }
    }

    public func first(for term: SearchTerm) async throws -> FlightPage {
        if let entry = entries[term], now() < entry.deadline { return entry.first }
        let batch = try await feed.read(term, offset: 0)
        let page = FlightPage(flights: batch.flights)
        entries[term] = Entry(deadline: now() + lifetime, first: page)
        return page
    }
}
