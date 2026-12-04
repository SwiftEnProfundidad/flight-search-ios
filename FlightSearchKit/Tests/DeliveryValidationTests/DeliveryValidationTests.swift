#if os(macOS)
import Foundation
import XCTest

final class DeliveryValidationTests: XCTestCase {
    func testSimulatorSelectionUsesCompatibleDestinations() throws {
        let run = makeSUT()
        let result = try run("""
        from select_simulator import choose
        phones = {"devices": {
            "com.apple.CoreSimulator.SimRuntime.iOS-16-4": [{"udid": "older", "name": "iPhone 14", "state": "Booted", "isAvailable": True}],
            "com.apple.CoreSimulator.SimRuntime.iOS-17-0": [{"udid": "ready", "name": "iPhone 15", "state": "Shutdown", "isAvailable": True}],
            "com.apple.CoreSimulator.SimRuntime.iOS-18-1": [{"udid": "newest", "name": "iPhone 16", "state": "Shutdown", "isAvailable": True}]}}
        allowed = {"older", "ready", "newest"}
        assert choose(phones, allowed, (17, 0)) == "newest"
        phones["devices"]["com.apple.CoreSimulator.SimRuntime.iOS-17-0"][0]["state"] = "Booted"
        assert choose(phones, allowed, (17, 0)) == "ready"
        """)
        XCTAssertEqual(result.status, 0, result.output)
    }

    func testTraceabilityRejectsAnUndiscoveredScenario() throws {
        let run = makeSUT()
        let source = """
        from check_examples import verify_links, enabled_methods
        method = "BoardUITests/BoardLaunchTests/testLaunchOffersFlightSearch()"
        def inventory(enabled):
            return {"errors": [], "values": [{"enabledTests": [{"identifier": method}] if enabled else [],
                    "disabledTests": [] if enabled else [{"identifier": method}]}]}
        def verify(enabled):
            verify_links({"testLaunchOffersFlightSearch"}, enabled_methods([inventory(enabled)]))
        """
        let enabled = try run(source + "\nverify(True)")
        XCTAssertEqual(enabled.status, 0, enabled.output)
        let disabled = try run(source + "\nverify(False)")
        XCTAssertNotEqual(disabled.status, 0)
        XCTAssertTrue(disabled.output.contains("Missing executable XCTest: testLaunchOffersFlightSearch"), disabled.output)
    }

    private func makeSUT(file: StaticString = #filePath) -> (String) throws -> (status: Int32, output: String) {
        let root = URL(fileURLWithPath: String(describing: file)).deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        return { source in
            let process = Process()
            process.currentDirectoryURL = root.appendingPathComponent("scripts")
            process.executableURL = URL(fileURLWithPath: "/usr/bin/env")
            process.arguments = ["python3", "-B", "-c", source]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = pipe
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return (process.terminationStatus, String(decoding: data, as: UTF8.self))
        }
    }
}
#endif
