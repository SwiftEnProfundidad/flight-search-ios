public struct Airport: Hashable, Sendable {
    public let code: String
    public let name: String

    public init(code: String, name: String) {
        self.code = code
        self.name = name
    }

    public static let benGurion = Airport(code: "TLV", name: "Tel Aviv")
}

public enum FlightDirection: String, Sendable { case arrival, departure }

public struct FlightOperation: Identifiable, Hashable, Sendable {
    public struct ID: Hashable, Sendable {
        let service: String
        let direction: FlightDirection
        let airportCode: String
        let time: BoardTime
    }

    public let service: String
    public let airline: String
    public let direction: FlightDirection
    public let counterpart: Airport
    public let scheduled: BoardTime
    public let terminal: String?
    public let status: String?

    public init(service: String, airline: String, direction: FlightDirection, counterpart: Airport,
                scheduled: BoardTime, terminal: String?, status: String?) {
        self.service = service
        self.airline = airline
        self.direction = direction
        self.counterpart = counterpart
        self.scheduled = scheduled
        self.terminal = terminal
        self.status = status
    }

    public var id: ID { ID(service: service, direction: direction, airportCode: counterpart.code, time: scheduled) }
    public var origin: Airport { direction == .arrival ? counterpart : .benGurion }
    public var destination: Airport { direction == .departure ? counterpart : .benGurion }
}
