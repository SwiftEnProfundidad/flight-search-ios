import Foundation

public enum SearchTerm: Hashable, Sendable {
    case prefixes([String])
    case service(carrier: String, number: String)

    public static func parse(_ input: String) -> Self? {
        let words = input.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
        guard !words.isEmpty else { return nil }
        if words.count == 2, words[0].count == 2, words[0].allSatisfy(\.isLetter),
           words[1].allSatisfy(\.isNumber) {
            return .service(carrier: words[0].uppercased(), number: words[1])
        }
        return .prefixes(words)
    }
}
