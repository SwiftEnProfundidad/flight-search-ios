import Foundation

enum PublisherFixture {
    static func record(stamp: String = "2024-02-29T12:15:00", direction: String = "A") -> [String: String] {
        ["CHOPER": "IB", "CHFLTN": "0398", "CHOPERD": "Iberia", "CHAORD": direction,
         "CHLOC1": "MAD", "CHLOC1T": "Madrid", "CHSTOL": stamp]
    }

    static func page(_ records: [Any], total: Int? = nil) throws -> PublishedPage {
        let envelope: [String: Any] = ["success": true, "result": ["records": records, "total": total ?? records.count]]
        return try PublishedPage(data: JSONSerialization.data(withJSONObject: envelope))
    }
}
