import SwiftUI

struct SearchBoardView: View {
    @State private var input = ""

    var body: some View {
        NavigationStack {
            List {
                TextField("Flight, airport, city or airline", text: $input)
                    .accessibilityIdentifier("flightQuery")
            }
            .navigationTitle("Search flights")
        }
    }
}
