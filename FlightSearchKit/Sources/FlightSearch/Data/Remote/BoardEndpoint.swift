import FlightDomain
import Foundation

public struct BoardEndpoint: Sendable {
    private static let boardResource = "e83f763b-b7d7-479e-b172-ae981ddc6de5"
    private static let fields = ["CHOPER", "CHFLTN", "CHOPERD", "CHAORD", "CHLOC1", "CHLOC1T", "CHLOC1TH",
                                 "CHLOC1D", "CHSTOL", "CHTERM", "CHRMINE"]

    public init() {}

    public func url(for term: SearchTerm, offset: Int, limit: Int = 50) throws -> URL {
        var parameters = [
            URLQueryItem(name: "resource_id", value: Self.boardResource),
            URLQueryItem(name: "limit", value: String(limit)),
            URLQueryItem(name: "offset", value: String(offset)),
            URLQueryItem(name: "fields", value: Self.fields.joined(separator: ",")),
            URLQueryItem(name: "sort", value: "CHSTOL asc, _id asc")
        ]
        switch try term.publisherQuery {
        case let .prefixes(words):
            guard !words.isEmpty else { break }
            parameters += [URLQueryItem(name: "q", value: words.map { $0 + ":*" }.joined(separator: " & ")),
                           URLQueryItem(name: "plain", value: "false"),
                           URLQueryItem(name: "language", value: "simple")]
        case let .service(carrier, number):
            let filters = try JSONEncoder().encode(["CHOPER": carrier, "CHFLTN": number])
            parameters.append(URLQueryItem(name: "filters", value: String(decoding: filters, as: UTF8.self)))
        }
        return try url(action: "datastore_search", parameters: parameters)
    }

    public func snapshotURL() throws -> URL {
        try publicationURL(includingRows: true)
    }

    func revisionURL() throws -> URL {
        try publicationURL(includingRows: false)
    }

    private func publicationURL(includingRows: Bool) throws -> URL {
        let columns = (["_id"] + Self.fields).map { "\"\($0)\"" }.joined(separator: ",")
        let rows = #"json_agg(board ORDER BY "CHSTOL", "_id")"#
        let digest = "md5((\(rows))::text) AS revision"
        let fields = includingRows ? "\(rows) AS flights, array_length(array_agg(\"_id\"), 1) AS total, \(digest)" : digest
        let sql = "SELECT \(fields) FROM (SELECT \(columns) FROM \"\(Self.boardResource)\") AS board"
        return try url(action: "datastore_search_sql", parameters: [URLQueryItem(name: "sql", value: sql)])
    }

    private func url(action: String, parameters: [URLQueryItem]) throws -> URL {
        var address = URLComponents()
        address.scheme = "https"
        address.host = "data.gov.il"
        address.path = "/api/3/action/" + action
        address.queryItems = parameters
        guard let url = address.url else { throw URLError(.badURL) }
        return url
    }
}
