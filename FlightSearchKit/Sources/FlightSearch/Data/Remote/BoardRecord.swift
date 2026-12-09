import FlightDomain
import Foundation

struct BoardRecord: Decodable {
    let flight: FlightOperation?
    private let words: [String]
    private let carrier: String?
    private let number: String?

    init(from decoder: any Decoder) throws {
        let fields = try? Fields(from: decoder)
        flight = fields?.operation
        words = SearchTerm.normalizedWords(in: (fields?.searchFields ?? []).joined(separator: " "))
        carrier = fields?.carrier?.text
        number = fields?.number?.text
    }

    func matches(_ query: SearchTerm) -> Bool {
        switch query {
        case let .service(carrier, number): return self.carrier == carrier && self.number == number
        case let .prefixes(prefixes):
            return prefixes.allSatisfy { prefix in words.contains { $0.hasPrefix(prefix) } }
        }
    }

    private struct Fields: Decodable {
        let carrier, number, airline, direction, airportCode, airportName, scheduled: OptionalText?
        let terminal: Terminal?
        let status, airportDescription, localCityName: OptionalText?

        struct OptionalText: Decodable {
            let text: String?

            init(from decoder: any Decoder) {
                text = try? decoder.singleValueContainer().decode(String.self)
            }
        }

        struct Terminal: Decodable {
            let label: String?

            init(from decoder: any Decoder) throws {
                let field = try decoder.singleValueContainer()
                if let number = try? field.decode(Int.self) {
                    label = String(number)
                } else {
                    label = try? field.decode(String.self)
                }
            }
        }

        enum CodingKeys: String, CodingKey {
            case carrier = "CHOPER", number = "CHFLTN", airline = "CHOPERD"
            case direction = "CHAORD", airportCode = "CHLOC1", airportName = "CHLOC1T"
            case scheduled = "CHSTOL", terminal = "CHTERM", status = "CHRMINE"
            case airportDescription = "CHLOC1D", localCityName = "CHLOC1TH"
        }

        var searchFields: [String] {
            [carrier, number, airline, airportCode, airportName, airportDescription, localCityName].compactMap { $0?.text }
        }

        var operation: FlightOperation? {
            guard let carrier = clean(carrier?.text), let number = clean(number?.text), let airline = clean(airline?.text),
                  let code = clean(airportCode?.text), let name = clean(airportName?.text),
                  let time = scheduled?.text.flatMap(BoardTime.init), let direction = direction?.text,
                  let kind = ["A": FlightDirection.arrival, "D": .departure][direction] else { return nil }
            return FlightOperation(service: carrier + number, airline: airline, direction: kind,
                                   counterpart: Airport(code: code, name: name), scheduled: time,
                                   terminal: clean(terminal?.label), status: clean(status?.text))
        }

        private func clean(_ text: String?) -> String? {
            guard let value = text?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
            return value
        }
    }
}
