import FlightData
import SwiftUI

@main
struct FlightSearchApp: App {
    private let feed = CKANBoard(session: URLSession(configuration: .flightBoard))

    var body: some Scene {
        WindowGroup {
            FlightBoardRoot(feed: feed)
        }
    }
}
