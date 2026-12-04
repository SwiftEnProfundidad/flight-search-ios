import FlightDomain
import Foundation

struct PagingDouble: FlightPaging {
    var next: @Sendable (PageCursor) async throws -> PageChange = { _ in throw URLError(.unsupportedURL) }

    func more(_ cursor: PageCursor) async throws -> PageChange { try await next(cursor) }
}
