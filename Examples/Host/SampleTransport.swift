import Foundation

actor SampleTransport {
    private var attemptedOffsets = Set<Int>()

    func load(_ url: URL) throws -> (Data, URLResponse) {
        let parameters = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let words = parameters.first { $0.name == "q" }?.value
        let offset = Int(parameters.first { $0.name == "offset" }?.value ?? "") ?? 0
        let wholeBoard = words == nil && !parameters.contains { $0.name == "filters" }
        if ProcessInfo.processInfo.arguments.contains("-SimulateBoardOutage"), wholeBoard, attemptedOffsets.insert(offset).inserted {
            throw URLError(.notConnectedToInternet)
        }

        let rows = try reportedRows()
        let visible: [[String: Any]]
        let total: Int
        if wholeBoard || words == "madrid:*" {
            total = rows.count
            visible = Array(rows.dropFirst(offset).prefix(2))
        } else if words == nil, let filters = parameters.first(where: { $0.name == "filters" })?.value,
                  let service = try? JSONDecoder().decode(Service.self, from: Data(filters.utf8)) {
            let matches = rows.filter { row in
                row["CHOPER"] as? String == service.carrier && row["CHFLTN"] as? String == service.number
            }
            visible = Array(matches.dropFirst(offset))
            total = matches.count
        } else {
            visible = []
            total = 0
        }
        let envelope: [String: Any] = ["success": true, "result": ["records": visible, "total": total]]
        guard let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
            throw URLError(.badURL)
        }
        return (try JSONSerialization.data(withJSONObject: envelope), response)
    }

    private struct Service: Decodable {
        let carrier: String
        let number: String

        enum CodingKeys: String, CodingKey {
            case carrier = "CHOPER", number = "CHFLTN"
        }
    }

    private func reportedRows() throws -> [[String: Any]] {
        guard let sample = Bundle.main.url(forResource: "recurring-services", withExtension: "json"),
              let rows = try JSONSerialization.jsonObject(with: Data(contentsOf: sample)) as? [[String: Any]] else {
            throw URLError(.cannotDecodeContentData)
        }
        return rows
    }
}
