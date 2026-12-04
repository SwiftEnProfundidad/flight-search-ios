import FlightDomain

enum FlightSamples {
    static func operation(_ service: String = "IB398", day: String = "2026-10-10",
                          airline: String = "Iberia", direction: FlightDirection = .arrival,
                          terminal: String? = nil, status: String? = nil) -> FlightOperation {
        guard let time = BoardTime(day + "T12:15:00") else { preconditionFailure("Invalid fixture date") }
        return FlightOperation(service: service, airline: airline, direction: direction,
                               counterpart: Airport(code: "MAD", name: "Madrid"), scheduled: time,
                               terminal: terminal, status: status)
    }
}
