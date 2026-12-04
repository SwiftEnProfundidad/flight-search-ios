import FlightApplication
import FlightDomain
import Observation

public enum SearchPhase: Equatable, Sendable {
    case idle, searching, noMatches, unavailable
    case matches(FlightPage)
}

public enum PageFooter: Equatable, Sendable { case ready, loading, retry }

@MainActor @Observable
public final class SearchBoard {
    public private(set) var query = ""
    public private(set) var phase: SearchPhase = .idle
    @ObservationIgnored private var current: Task<Void, Never>?
    public private(set) var footer: PageFooter = .ready
    private let search: FindFlights
    private let loadNext: LoadNextFlights

    private let typingDelay = Duration.milliseconds(300)
    private let wait: @Sendable (Duration) async throws -> Void

    public init(search: FindFlights, loadNext: LoadNextFlights,
                wait: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) {
        self.search = search
        self.loadNext = loadNext
        self.wait = wait
    }

    deinit { current?.cancel() }

    @discardableResult
    public func edit(_ text: String) -> Task<Void, Never>? {
        current?.cancel()
        current = nil
        footer = .ready
        query = text
        guard let term = SearchTerm.parse(text) else {
            phase = .idle
            return nil
        }
        phase = .searching
        let task = Task { [weak self, search, wait, typingDelay] in
            do {
                try await wait(typingDelay)
                try Task.checkCancellation()
                let page = try await search(term)
                try Task.checkCancellation()
                self?.show(page)
            } catch {
                guard !Task.isCancelled else { return }
                self?.phase = .unavailable
            }
        }
        current = task
        return task
    }

    @discardableResult
    public func loadMore() -> Task<Void, Never>? {
        guard case let .matches(list) = phase, list.next != nil, footer != .loading else { return nil }
        footer = .loading
        let task = Task { [weak self, loadNext] in
            do {
                let page = try await loadNext(after: list)
                try Task.checkCancellation()
                self?.show(page)
                self?.footer = .ready
            } catch {
                guard !Task.isCancelled else { return }
                self?.footer = .retry
            }
        }
        current = task
        return task
    }

    private func show(_ page: FlightPage) {
        phase = page.flights.isEmpty && page.next == nil ? .noMatches : .matches(page)
    }

    @discardableResult
    public func retry() -> Task<Void, Never>? { edit(query) }
}
