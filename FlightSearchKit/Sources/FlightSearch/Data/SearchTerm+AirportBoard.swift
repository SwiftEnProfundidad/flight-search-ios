import FlightDomain

extension SearchTerm {
    private static let localAirportWords = (Airport.benGurion.code + " " + Airport.benGurion.name)
        .lowercased().split(separator: " ")

    var publisherQuery: Self {
        guard case let .prefixes(words) = self else { return self }
        let required = words.flatMap(Self.normalizedWords(in:)).filter { prefix in
            !Self.localAirportWords.contains { $0.hasPrefix(prefix) }
        }
        return .prefixes(Set(required).sorted())
    }
}
