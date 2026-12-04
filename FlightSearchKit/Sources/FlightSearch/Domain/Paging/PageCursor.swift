import Foundation

public struct PageCursor: Equatable, Sendable {
    public let term: SearchTerm
    public let offset: Int
    public let edition: UUID

    public init(term: SearchTerm, offset: Int, edition: UUID) {
        self.term = term
        self.offset = offset
        self.edition = edition
    }
}
