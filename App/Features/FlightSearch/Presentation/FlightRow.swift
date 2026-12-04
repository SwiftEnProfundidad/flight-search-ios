import FlightDomain
import SwiftUI

struct FlightRow: View {
    let flight: FlightOperation
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading) {
            Text(verbatim: flight.service).font(.headline)
            Text(verbatim: flight.airline)
            Text(verbatim: "\(flight.origin.code) → \(flight.destination.code)")
            Text(verbatim: flight.scheduled.formatted(for: locale))
                .font(.subheadline).foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }
}
