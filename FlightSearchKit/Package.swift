// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FlightSearchKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "FlightDomain", targets: ["FlightDomain"])
    ],
    targets: [
        .target(name: "FlightDomain", dependencies: [], path: "Sources/FlightSearch/Domain"),
        .testTarget(name: "FlightSearchTests", dependencies: ["FlightDomain"])
    ]
)
