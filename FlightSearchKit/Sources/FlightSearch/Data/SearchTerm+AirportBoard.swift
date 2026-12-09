import FlightDomain
import Foundation

extension SearchTerm {
    private static let localAirportWords = (Airport.benGurion.code + " " + Airport.benGurion.name)
        .lowercased().split(separator: " ")

    var publisherQuery: Self {
        get throws {
            guard case let .prefixes(words) = self, !words.isEmpty else { return self }
            let normalized = words.flatMap(Self.normalizedWords(in:))
            guard !normalized.isEmpty else { throw URLError(.badURL) }
            let required = normalized.filter { prefix in
                !Self.localAirportWords.contains { $0.hasPrefix(prefix) }
            }
            return .prefixes(Set(required).sorted())
        }
    }
}
