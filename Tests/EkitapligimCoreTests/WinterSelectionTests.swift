import Foundation
import XCTest
@testable import EkitapligimCore

final class WinterSelectionTests: XCTestCase {
    func testCampaignRequiresExplicitBooleanAndPreservesOlderResponses() throws {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        for (field, expected) in [("", nil), (",\"new_year_2027\":false", false),
                                  (",\"new_year_2027\":true", true), (",\"new_year_2027\":null", nil),
                                  (",\"new_year_2027\":\"false\"", nil), (",\"new_year_2027\":1", nil)] {
            let stats = try decoder.decode(SiteStatsDTO.self, from: Data("{\"total_books\":42\(field)}".utf8))
            XCTAssertEqual(stats.totalBooks, 42)
            XCTAssertEqual(stats.newYear2027, expected)
        }
    }

    func testCampaignOrderAndPublicCoverReferences() {
        XCTAssertEqual(WinterPick.selection.map(\.id),
                       ["14916", "7649", "10152", "8331", "38388", "26002", "8724",
                        "13215", "14367", "18113", "11450", "9918", "14971", "5858"])
        for pick in WinterPick.selection {
            let url = URL(string: pick.coverURL)
            XCTAssertEqual(url?.scheme, "https")
            XCTAssertEqual(url?.host, "ekitapligim.com")
            XCTAssertEqual(url?.lastPathComponent, "\(pick.id).jpg")
            XCTAssertFalse(pick.title.isEmpty || pick.author.isEmpty)
        }
        XCTAssertNotEqual(WinterL10n.text("shelf"), "shelf")
    }
}
