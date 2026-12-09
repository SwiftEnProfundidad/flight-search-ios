import Foundation

actor SampleTransport {
    private var attempted = Set<String>()

    func load(_ url: URL) throws -> (Data, URLResponse) {
        let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        guard let sql = items.first(where: { $0.name == "sql" })?.value else { throw URLError(.badURL) }
        if ProcessInfo.processInfo.arguments.contains("-SimulateBoardOutage"), attempted.insert(sql).inserted {
            throw URLError(.notConnectedToInternet)
        }

        var aggregate: [String: Any] = ["revision": "recurring-services-v1"]
        if sql.contains(" AS flights") {
            guard let sample = Bundle.main.url(forResource: "recurring-services", withExtension: "json"),
                  let rows = try JSONSerialization.jsonObject(with: Data(contentsOf: sample)) as? [[String: Any]] else {
                throw URLError(.cannotDecodeContentData)
            }
            aggregate["flights"] = rows
            aggregate["total"] = rows.count
        }
        let envelope: [String: Any] = ["success": true, "result": ["records": [aggregate]]]
        guard let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
            throw URLError(.badURL)
        }
        return (try JSONSerialization.data(withJSONObject: envelope), response)
    }
}
