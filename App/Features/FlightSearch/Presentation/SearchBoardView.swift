import FlightDomain
import FlightPresentation
import SwiftUI

struct SearchBoardView: View {
    let model: SearchBoard
    @FocusState private var editing: Bool

    var body: some View {
        NavigationStack {
            List {
                TextField("Flight, airport, city or airline", text: Binding(get: { model.query }, set: { model.edit($0) }))
                    .autocorrectionDisabled()
                    .textInputAutocapitalization(.never)
                    .focused($editing)
                    .submitLabel(.search)
                    .onSubmit { editing = false }
                    .accessibilityIdentifier("flightQuery")
                BoardResultsView(model: model)
            }
            .navigationTitle("Search flights")
            .navigationDestination(for: FlightOperation.self) { FlightDetailView(flight: $0) }
        }
    }
}
