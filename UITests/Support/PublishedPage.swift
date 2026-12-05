import Foundation

struct PublishedPage {
    struct Service {
        let carrier: String
        let number: String
    }

    let candidate: Service?
    let count: Int
    let total: Int

    @MainActor
    static func firstNavigable(load: (Int) async throws -> Self) async throws -> Service? {
        var offset = 0
        repeat {
            let page = try await load(offset)
            if let found = page.candidate { return found }
            offset += page.count
            if page.count == 0 || offset >= page.total { return nil }
        } while true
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
        candidate = records.lazy.compactMap { record -> Service? in
            guard let row = record as? [String: Any],
                  let carrier = row["CHOPER"] as? String, carrier.wholeMatch(of: /[A-Z]{3}|[A-Z0-9]{2}/) != nil,
                  carrier.contains(where: \.isLetter), let number = row["CHFLTN"] as? String,
                  number.wholeMatch(of: /[0-9]{1,4}[A-Z]?/) != nil,
                  let direction = row["CHAORD"] as? String, ["A", "D"].contains(direction),
                  ["CHLOC1", "CHLOC1T", "CHOPERD"].allSatisfy({ field in
                      (row[field] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false
                  }),
                  let stamp = row["CHSTOL"] as? String, let date = clock.date(from: stamp),
                  clock.string(from: date) == stamp else { return nil }
            return Service(carrier: carrier, number: number)
        }.first
    }
}
