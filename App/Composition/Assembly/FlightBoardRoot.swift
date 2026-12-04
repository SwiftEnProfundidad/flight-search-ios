import FlightApplication
import FlightData
import FlightDomain
import FlightPresentation
import SwiftUI

struct FlightBoardRoot: View {
    @State private var board: SearchBoard

    init(feed: any BoardFeed) {
        let repository = RecentBoard(feed: feed)
        _board = State(initialValue: SearchBoard(search: FindFlights(repository: repository), loadNext: LoadNextFlights(paging: repository)))
    }

    var body: some View { SearchBoardView(model: board) }
}
