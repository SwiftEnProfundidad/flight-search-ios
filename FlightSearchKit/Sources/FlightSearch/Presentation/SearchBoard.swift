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
    private let search: FindFlights

    public init(search: FindFlights) { self.search = search }

    @discardableResult
    public func edit(_ text: String) -> Task<Void, Never>? {
        query = text
        guard SearchTerm.parse(text) != nil else {
            phase = .idle
            return nil
        }
        phase = .searching
        return Task { [weak self, search] in
            do {
                guard let page = try await search(text) else { return }
                self?.phase = page.flights.isEmpty ? .noMatches : .matches(page)
            } catch {
                self?.phase = .unavailable
            }
        }
    }

    @discardableResult
    public func retry() -> Task<Void, Never>? { edit(query) }
}
