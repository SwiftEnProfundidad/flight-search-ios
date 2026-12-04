// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FlightSearchKit",
    defaultLocalization: "en",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "FlightApplication", targets: ["FlightApplication"]),
        .library(name: "FlightDomain", targets: ["FlightDomain"]),
        .library(name: "FlightData", targets: ["FlightData"]),
        .library(name: "FlightPresentation", targets: ["FlightPresentation"])
    ],
    targets: [
        .target(name: "FlightApplication", dependencies: ["FlightDomain"], path: "Sources/FlightSearch/Application"),
        .target(name: "FlightDomain", dependencies: [], path: "Sources/FlightSearch/Domain"),
        .target(name: "FlightData", dependencies: ["FlightDomain"], path: "Sources/FlightSearch/Data"),
        .target(name: "FlightPresentation", dependencies: ["FlightDomain", "FlightApplication"], path: "Sources/FlightSearch/Presentation", resources: [.process("Resources")]),
        .testTarget(name: "DeliveryValidationTests"),
        .testTarget(name: "FlightSearchTests", dependencies: ["FlightApplication", "FlightDomain", "FlightData", "FlightPresentation"])
    ]
)
