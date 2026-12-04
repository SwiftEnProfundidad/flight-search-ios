public struct Airport: Hashable, Sendable {
    public let code: String
    public let name: String

    public init(code: String, name: String) {
        self.code = code
        self.name = name
    }

    public static let benGurion = Airport(code: "TLV", name: "Tel Aviv")
}
