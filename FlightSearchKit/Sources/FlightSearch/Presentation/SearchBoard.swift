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
    @ObservationIgnored private var revision: UInt64 = 0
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
        revision += 1
        current?.cancel()
        current = nil
        footer = .ready
        query = text
        guard let term = SearchTerm.parse(text) else {
            phase = .idle
            return nil
        }
        phase = .searching
        return perform({ [wait, typingDelay, search] in
            try await wait(typingDelay)
            try Task.checkCancellation()
            return try await search(term)
        }, onFailure: { board, cancelled in
            board.phase = cancelled ? .idle : .unavailable
        })
    }

    @discardableResult
    public func loadMore() -> Task<Void, Never>? {
        guard case let .matches(list) = phase, list.next != nil, footer != .loading else { return nil }
        footer = .loading
        return perform({ [loadNext] in
            try await loadNext(after: list)
        }, onFailure: { board, cancelled in
            board.footer = cancelled ? .ready : .retry
        })
    }

    private func perform(_ load: @escaping @MainActor () async throws -> FlightPage,
                         onFailure: @escaping @MainActor (SearchBoard, Bool) -> Void) -> Task<Void, Never> {
        let owner = revision
        let task = Task { [weak self] in
            do {
                let page = try await load()
                try Task.checkCancellation()
                guard let self, revision == owner else { return }
                show(page)
                footer = .ready
            } catch {
                guard let self, revision == owner else { return }
                onFailure(self, Task.isCancelled)
            }
            self?.current = nil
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
