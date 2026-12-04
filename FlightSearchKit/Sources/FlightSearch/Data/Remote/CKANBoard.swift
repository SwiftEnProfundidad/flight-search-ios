import FlightDomain
import Foundation

public struct CKANBoard: BoardFeed {
    public typealias Load = @Sendable (URL) async throws -> (Data, URLResponse)

    private let load: Load
    private let endpoint = BoardEndpoint()

    public init(load: @escaping Load) { self.load = load }

    public init(session: URLSession) {
        self.init { try await session.data(from: $0) }
    }

    public func read(_ term: SearchTerm, offset: Int) async throws -> BoardBatch {
        let (data, response) = try await load(endpoint.url(for: term, offset: offset))
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        let envelope = try JSONDecoder().decode(Envelope.self, from: data)
        guard envelope.success, envelope.result.total >= 0 else { throw URLError(.cannotParseResponse) }
        let page = envelope.result
        return BoardBatch(flights: page.records.compactMap(\.flight), received: page.records.count, total: page.total)
    }

    private struct Envelope: Decodable {
        let success: Bool
        let result: Page

        struct Page: Decodable {
            let total: Int
            let records: [BoardRecord]
        }
    }
}
