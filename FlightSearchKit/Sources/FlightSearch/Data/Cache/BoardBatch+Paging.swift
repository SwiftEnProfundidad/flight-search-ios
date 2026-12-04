import FlightDomain
import Foundation

extension BoardBatch {
    func page(for term: SearchTerm, offset: Int, edition: UUID) -> FlightPage {
        let following = offset + received
        let cursor = received > 0 && following < total ? PageCursor(term: term, offset: following, edition: edition) : nil
        return FlightPage(flights: flights, total: total, next: cursor)
    }
}
