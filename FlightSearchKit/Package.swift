// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FlightSearchKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "FlightDomain", targets: ["FlightDomain"]),
        .library(name: "FlightData", targets: ["FlightData"])
    ],
    targets: [
        .target(name: "FlightDomain", dependencies: [], path: "Sources/FlightSearch/Domain"),
        .target(name: "FlightData", dependencies: ["FlightDomain"], path: "Sources/FlightSearch/Data"),
        .testTarget(name: "FlightSearchTests", dependencies: ["FlightDomain", "FlightData"])
    ]
)
