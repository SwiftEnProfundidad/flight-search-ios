import FlightDomain
import Observation

public enum SearchPhase: Equatable, Sendable {
    case idle, searching, noMatches, unavailable
    case matches(FlightPage)
}

@MainActor @Observable
public final class SearchBoard {
    public private(set) var query = ""
    public private(set) var phase: SearchPhase = .idle
    @ObservationIgnored private var current: Task<Void, Never>?
    private let search: FindFlights

    private let typingDelay = Duration.milliseconds(300)
    private let wait: @Sendable (Duration) async throws -> Void

    public init(search: FindFlights, wait: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) {
        self.search = search
        self.wait = wait
    }

    @discardableResult
    public func edit(_ text: String) -> Task<Void, Never>? {
        current?.cancel()
        current = nil
        query = text
        guard SearchTerm.parse(text) != nil else {
            phase = .idle
            return nil
        }
        phase = .searching
        let task = Task { [weak self, search, wait, typingDelay] in
            do {
                try await wait(typingDelay)
                try Task.checkCancellation()
                guard let page = try await search(text) else { return }
                try Task.checkCancellation()
                self?.phase = page.flights.isEmpty ? .noMatches : .matches(page)
            } catch {
                guard !Task.isCancelled else { return }
                self?.phase = .unavailable
            }
        }
        current = task
        return task
    }

    @discardableResult
    public func retry() -> Task<Void, Never>? { edit(query) }
}
