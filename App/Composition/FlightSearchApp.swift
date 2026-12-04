import FlightData
import SwiftUI

@main
struct FlightSearchApp: App {
    var body: some Scene {
        WindowGroup {
            FlightBoardRoot(feed: CKANBoard(session: URLSession(configuration: .flightBoard)))
        }
    }
}
