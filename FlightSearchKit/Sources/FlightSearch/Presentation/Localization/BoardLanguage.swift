import Foundation

public enum BoardLanguage: String, Sendable {
    case english = "en"
    case spanish = "es"

    public static func preferred(_ identifiers: [String]) -> Self {
        identifiers.lazy.compactMap { identifier in
            Locale.Language(identifier: identifier).languageCode.flatMap { Self(rawValue: $0.identifier) }
        }.first ?? .english
    }

    public func status(_ report: String?) -> String? {
        guard let report else { return nil }
        let source = report.uppercased()
        let key = source == "CANCELED" ? "CANCELLED" : source
        guard let language = Bundle.module.url(forResource: rawValue, withExtension: "lproj"),
              let translations = Bundle(url: language) else { return report }
        return translations.localizedString(forKey: key, value: report, table: "AirportStatus")
    }
}
