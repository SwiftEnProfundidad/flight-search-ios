import FlightDomain
import Foundation

public struct BoardEndpoint: Sendable {
    private static let boardResource = "e83f763b-b7d7-479e-b172-ae981ddc6de5"
    private static let pageSize = 50

    public init() {}

    public func url(for term: SearchTerm, offset: Int) throws -> URL {
        var address = URLComponents()
        address.scheme = "https"
        address.host = "data.gov.il"
        address.path = "/api/3/action/datastore_search"
        var parameters = [
            URLQueryItem(name: "resource_id", value: Self.boardResource),
            URLQueryItem(name: "limit", value: String(Self.pageSize)),
            URLQueryItem(name: "offset", value: String(offset)),
            URLQueryItem(name: "sort", value: "CHSTOL asc, _id asc")
        ]
        switch term.publisherQuery {
        case let .prefixes(words):
            guard !words.isEmpty else { break }
            parameters += [URLQueryItem(name: "q", value: words.map { $0 + ":*" }.joined(separator: " & ")),
                           URLQueryItem(name: "plain", value: "false"),
                           URLQueryItem(name: "language", value: "simple")]
        case let .service(carrier, number):
            let filters = try JSONEncoder().encode(["CHOPER": carrier, "CHFLTN": number])
            parameters.append(URLQueryItem(name: "filters", value: String(decoding: filters, as: UTF8.self)))
        }
        address.queryItems = parameters
        guard let url = address.url else { throw URLError(.badURL) }
        return url
    }
}
