import Foundation

public enum SearchTerm: Hashable, Sendable {
    case prefixes([String])
    case service(carrier: String, number: String)

    public static func parse(_ input: String) -> Self? {
        let candidate = input.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
        if let match = candidate.wholeMatch(of: /([A-Z]{3}|[A-Z0-9]{2})[\s-]*([0-9]{1,4}[A-Z]?)/),
           match.1.contains(where: \.isLetter) {
            return .service(carrier: String(match.1), number: String(match.2))
        }
        let words = input.folding(options: [.diacriticInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
        return words.isEmpty ? nil : .prefixes(words)
    }
}
