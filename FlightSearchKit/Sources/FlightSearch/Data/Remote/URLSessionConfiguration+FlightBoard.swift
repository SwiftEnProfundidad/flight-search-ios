import Foundation

public extension URLSessionConfiguration {
    static var flightBoard: URLSessionConfiguration {
        let configuration = Self.ephemeral
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        return configuration
    }
}
