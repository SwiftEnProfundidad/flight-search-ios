import FlightData
import Foundation
import SwiftUI

@main
struct SampleApp: App {
    var body: some Scene {
        WindowGroup {
            FlightBoardRoot(feed: CKANBoard { url in
                guard let fixture = Bundle.main.url(forResource: "recurring-services", withExtension: "json"),
                      let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil) else {
                    throw URLError(.resourceUnavailable)
                }
                return (try Data(contentsOf: fixture), response)
            })
        }
    }
}
