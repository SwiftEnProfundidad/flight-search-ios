import FlightDomain
import FlightPresentation
import XCTest

final class PassengerLanguageTests: XCTestCase {
    func testPreferredSupportedLanguageWins() {
        XCTAssertEqual(BoardLanguage.preferred(["fr-FR", "es-MX", "en-GB"]), .spanish)
        XCTAssertEqual(BoardLanguage.preferred(["en-GB", "es-ES"]), .english)
        XCTAssertEqual(BoardLanguage.preferred(["de-DE", "fr"]), .english)
        XCTAssertEqual(BoardLanguage.preferred([]), .english)
    }

    func testStatusUsesPassengerLanguage() {
        let terms = [("LANDED", "Landed", "Aterrizado"), ("LANDING", "Landing", "Aterrizando"),
                     ("ON TIME", "On time", "En hora"), ("DELAYED", "Delayed", "Retrasado"),
                     ("CANCELED", "Cancelled", "Cancelado"), ("CANCELLED", "Cancelled", "Cancelado"),
                     ("NOT FINAL", "Not final", "Provisional"), ("FINAL", "Final", "Confirmado"),
                     ("EARLY", "Early", "Adelantado"), ("DEPARTED", "Departed", "Ha salido"), ("BOARDING", "Boarding", "Embarcando")]
        for (report, english, spanish) in terms {
            XCTAssertEqual(BoardLanguage.english.status(report), english)
            XCTAssertEqual(BoardLanguage.spanish.status(report.lowercased()), spanish)
        }
        XCTAssertEqual(BoardLanguage.spanish.status("Gate change"), "Gate change")
        XCTAssertNil(BoardLanguage.spanish.status(nil))
    }

    func testWallClockFormattingPreservesAirportTime() throws {
        let scheduled = try XCTUnwrap(BoardTime("2026-07-14T17:42:00"))
        XCTAssertTrue(scheduled.formatted(for: Locale(identifier: "es_ES")).contains("17:42"))
        XCTAssertTrue(scheduled.formatted(for: Locale(identifier: "en_US")).contains("5:42"))
    }
}
