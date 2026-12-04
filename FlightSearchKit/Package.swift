// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FlightSearchKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "FlightDomain", targets: ["FlightDomain"]),
        .library(name: "FlightData", targets: ["FlightData"]),
        .library(name: "FlightPresentation", targets: ["FlightPresentation"])
    ],
    targets: [
        .target(name: "FlightDomain", dependencies: [], path: "Sources/FlightSearch/Domain"),
        .target(name: "FlightData", dependencies: ["FlightDomain"], path: "Sources/FlightSearch/Data"),
        .target(name: "FlightPresentation", dependencies: ["FlightDomain"], path: "Sources/FlightSearch/Presentation"),
        .testTarget(name: "FlightSearchTests", dependencies: ["FlightDomain", "FlightData", "FlightPresentation"])
    ]
)
