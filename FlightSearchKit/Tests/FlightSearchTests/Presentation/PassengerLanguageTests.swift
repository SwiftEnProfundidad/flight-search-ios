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
                     ("DEPARTED", "Departed", "Ha salido"), ("BOARDING", "Boarding", "Embarcando")]
        for (report, english, spanish) in terms {
            XCTAssertEqual(BoardLanguage.english.status(report), english)
            XCTAssertEqual(BoardLanguage.spanish.status(report.lowercased()), spanish)
        }
        XCTAssertEqual(BoardLanguage.spanish.status("Gate change"), "Gate change")
        XCTAssertNil(BoardLanguage.spanish.status(nil))
    }
}
