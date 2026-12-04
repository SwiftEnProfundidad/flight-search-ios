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
        let translation: (english: String, spanish: String)
        switch report.uppercased() {
        case "LANDED": translation = ("Landed", "Aterrizado")
        case "LANDING": translation = ("Landing", "Aterrizando")
        case "ON TIME": translation = ("On time", "En hora")
        case "DELAYED": translation = ("Delayed", "Retrasado")
        case "CANCELED", "CANCELLED": translation = ("Cancelled", "Cancelado")
        case "DEPARTED": translation = ("Departed", "Ha salido")
        case "BOARDING": translation = ("Boarding", "Embarcando")
        default: return report
        }
        return self == .spanish ? translation.spanish : translation.english
    }
}
