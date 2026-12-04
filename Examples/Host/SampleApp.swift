import FlightData
import SwiftUI

@main
struct SampleApp: App {
    private let transport = SampleTransport()

    var body: some Scene {
        WindowGroup {
            FlightBoardRoot(feed: CKANBoard { try await transport.load($0) })
        }
    }
}
