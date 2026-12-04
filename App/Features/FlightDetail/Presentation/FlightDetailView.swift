import FlightDomain
import FlightPresentation
import SwiftUI

struct FlightDetailView: View {
    let flight: FlightOperation
    @Environment(\.locale) private var locale

    var body: some View {
        List {
            DetailField("Flight number", value: flight.service, id: "flightNumber")
            DetailField("Airline", value: flight.airline, id: "airline")
            DetailField("Origin", value: airport(flight.origin), id: "origin")
            DetailField("Destination", value: airport(flight.destination), id: "destination")
            DetailField("Scheduled", value: flight.scheduled.formatted(for: locale), id: "scheduled")
            DetailField("Direction", value: direction, id: "direction")
            if let terminal = flight.terminal { DetailField("Terminal", value: terminal, id: "terminal") }
            if let status = BoardLanguage.preferred([locale.identifier]).status(flight.status) {
                DetailField("Status", value: status, id: "status")
            }
        }
        .navigationTitle("Flight details")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func airport(_ airport: Airport) -> String { "\(airport.name) (\(airport.code))" }

    private var direction: String {
        flight.direction == .arrival ? String(localized: "Arrival", locale: locale) : String(localized: "Departure", locale: locale)
    }
}

private struct DetailField: View {
    let title: LocalizedStringKey
    let value: String
    let id: String

    init(_ title: LocalizedStringKey, value: String, id: String) {
        self.title = title
        self.value = value
        self.id = id
    }

    var body: some View {
        VStack(alignment: .leading) {
            Text(title).font(.subheadline).foregroundStyle(.secondary)
            Text(verbatim: value).fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(verbatim: value))
        .accessibilityIdentifier(id)
    }
}
