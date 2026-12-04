import FlightDomain
import FlightPresentation
import SwiftUI

struct BoardResultsView: View {
    let model: SearchBoard

    @ViewBuilder var body: some View {
        switch model.phase {
        case .idle: EmptyView()
        case .searching: ProgressView("Searching flights")
        case .noMatches: Text("No matching flights")
        case .unavailable:
            Text("Flight board unavailable")
            Button("Try again") { model.retry() }
        case let .matches(page):
            Text("Flights shown: \(page.flights.count) of \(page.total)")
                .font(.subheadline)
                .accessibilityIdentifier("resultCount")
            ForEach(page.flights) { flight in
                NavigationLink(value: flight) { FlightRow(flight: flight) }
                    .accessibilityIdentifier("operationRow")
            }
            if page.next != nil { pagination }
        }
    }

    @ViewBuilder private var pagination: some View {
        switch model.footer {
        case .ready: Button("Load more flights") { model.loadMore() }
        case .loading: ProgressView("Loading more flights")
        case .retry: Button("Retry loading more") { model.loadMore() }
        }
    }
}
