import Foundation

struct PublishedPage {
    struct Airport {
        let code: String
        let name: String
        var displayName: String { "\(name) (\(code))" }
    }

    struct Operation {
        let service: String
        let origin: Airport
        let destination: Airport
        let time: Date

        var route: String { "\(origin.code) → \(destination.code)" }

        var scheduled: String {
            time.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened, locale: Locale(identifier: "en_US"),
                                            calendar: Calendar(identifier: .gregorian), timeZone: .gmt))
        }
    }

    let candidate: Operation?
    private let count: Int
    private let total: Int

    static func firstNavigable(load: @Sendable (Int) async throws -> Self) async throws -> Operation? {
        var offset = 0
        while true {
            let page = try await load(offset)
            if let found = page.candidate { return found }
            if offset == 0 && page.count == 0 && page.total == 0 { return nil }
            offset += page.count
            guard page.count > 0 && offset < page.total else {
                throw URLError(.cannotParseResponse, userInfo: [NSLocalizedDescriptionKey:
                    "No recognizable operation after reading \(offset) records. The last reported total was \(page.total)."])
            }
        }
    }

    init(data: Data) throws {
        let object = try JSONSerialization.jsonObject(with: data)
        guard let envelope = object as? [String: Any], envelope["success"] as? Bool == true,
              let result = envelope["result"] as? [String: Any],
              let records = result["records"] as? [Any], let total = result["total"] as? Int, total >= 0 else {
            throw URLError(.cannotParseResponse)
        }
        let clock = DateFormatter()
        clock.locale = Locale(identifier: "en_US_POSIX")
        clock.calendar = Calendar(identifier: .gregorian)
        clock.timeZone = .gmt
        clock.dateFormat = "yyyy-MM-dd'T'HH:mm:ss"
        clock.isLenient = false
        self.total = total
        count = records.count
        candidate = records.lazy.compactMap { Self.operation(in: $0, clock: clock) }.first
    }

    private static func operation(in record: Any, clock: DateFormatter) -> Operation? {
        guard let row = record as? [String: Any] else { return nil }
        func text(_ key: String) -> String? {
            guard let value = (row[key] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !value.isEmpty else { return nil }
            return value
        }
        guard let carrier = row["CHOPER"] as? String, carrier.wholeMatch(of: /[A-Z]{3}|[A-Z0-9]{2}/) != nil,
              carrier.contains(where: \.isLetter), let number = row["CHFLTN"] as? String,
              number.wholeMatch(of: /[0-9]{1,4}[A-Z]?/) != nil, text("CHOPERD") != nil,
              let direction = row["CHAORD"] as? String, ["A", "D"].contains(direction),
              let code = text("CHLOC1"), let name = text("CHLOC1T"),
              let stamp = row["CHSTOL"] as? String, let date = clock.date(from: stamp),
              clock.string(from: date) == stamp else { return nil }
        let local = Airport(code: "TLV", name: "Tel Aviv")
        let remote = Airport(code: code, name: name)
        let (origin, destination) = direction == "A" ? (remote, local) : (local, remote)
        return Operation(service: carrier + number, origin: origin, destination: destination, time: date)
    }
}
