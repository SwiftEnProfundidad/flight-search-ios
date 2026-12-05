import FlightDomain
import Foundation

struct BoardRecord: Decodable {
    let flight: FlightOperation?

    init(from decoder: any Decoder) throws {
        flight = (try? Fields(from: decoder))?.operation
    }

    private struct Fields: Decodable {
        let carrier, number, airline, direction, airportCode, airportName, scheduled: String
        let terminal: Terminal?
        let status: Status?

        struct Status: Decodable {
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
        }

        var operation: FlightOperation? {
            guard let carrier = clean(carrier), let number = clean(number), let airline = clean(airline),
                  let code = clean(airportCode), let name = clean(airportName), let time = BoardTime(scheduled),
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
