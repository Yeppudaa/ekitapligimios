import Foundation
import XCTest
@testable import EkitapligimCore
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

final class ReaderAccountTests: XCTestCase {
    private func page(_ section: ReaderSetting, target: String = "detail/17", remove: Bool = true) throws -> ReaderAccountPageDTO {
        let object: [String: Any] = [
            "section": section.rawValue, "owner": "12", "page": 1, "more": false,
            "values": ["visible": "0", "activity_visible": "1", "signature": "a"],
            "items": [["id": "23", "title": "item", "body": "", "target": target, "remove": remove] as [String: Any]]
        ]
        return try JSONDecoder().decode(ReaderAccountPageDTO.self, from: JSONSerialization.data(withJSONObject: object))
    }

    func testSettingsAndMenuRequestConstruction() throws {
        let config = try AppConfig.production()
        let service = ReaderAccountRepository(webBaseURL: config.webBaseURL, tokens: AccountSessionStub(), refresh: { _ in })
        let menu = try service.makeRequest(owner: "12", token: "ms_at_fixture", request: nil)
        XCTAssertEqual(menu.url?.path, "/iyzico/mobil-abonelik")
        XCTAssertEqual(menu.httpMethod, "POST")
        XCTAssertEqual(menu.httpBody, Data("operation=account_menu".utf8))
        let request = try service.makeRequest(owner: "12", token: "ms_at_fixture", request: "imza &+🌟")
        XCTAssertEqual(request.url?.path, "/mobil-hesap/index.php")
        XCTAssertFalse(request.httpShouldHandleCookies)
        XCTAssertEqual(request.httpBody, Data("owner=12&request=imza+%26%2B%F0%9F%8C%9F".utf8))
        XCTAssertThrowsError(try service.makeRequest(owner: "", token: "ms_at_fixture", request: nil))
        let invalid = ReaderAccountRepository(webBaseURL: try XCTUnwrap(URL(string: "https://example.invalid/")),
                                              tokens: AccountSessionStub(), refresh: { _ in })
        XCTAssertThrowsError(try invalid.makeRequest(owner: "12", token: "ms_at_fixture", request: nil))
    }

    func testSettingsReaderBindsOwnerSectionAndPage() throws {
        for section in ReaderSetting.allCases {
            let query = try ReaderAccountOperation.read(section, 2).payload(for: "12")
            XCTAssertEqual(query.page, 2)
            XCTAssertEqual(query.action, "read")
            let result = try page(section)
            try result.validate(owner: "12", section: section, page: 1)
            XCTAssertThrowsError(try result.validate(owner: "24", section: section, page: 1))
            XCTAssertThrowsError(try result.validate(owner: "12", section: section, page: 2))
        }
        XCTAssertThrowsError(try page(.security).validate(owner: "12", section: .newsletter, page: 1))
        XCTAssertThrowsError(try ReaderAccountOperation.read(.security, 0).payload(for: "12"))
    }

    func testOnlyChangedFieldsWithMatchingPriorValuesAreSent() throws {
        let original = try page(.privacy)
        let input = try ReaderAccountOperation.save(original, ["visible":"1","activity_visible":"1"]).payload(for: "12")
        XCTAssertEqual(input.changes, ["visible":"1"])
        XCTAssertEqual(input.before, ["visible":"0"])
        XCTAssertThrowsError(try ReaderAccountOperation.save(original, original.values).payload(for: "12"))
        XCTAssertThrowsError(try ReaderAccountOperation.save(original, ["other":"1"]).payload(for: "12"))
        XCTAssertThrowsError(try ReaderAccountOperation.save(original, ["visible":"1"]).payload(for: "24"))
        XCTAssertThrowsError(try ReaderAccountOperation.save(page(.security), ["visible":"1"]).payload(for: "12"))
    }

    func testRemovalRespectsSectionAndRowPermission() throws {
        for section in ReaderSetting.allCases {
            let original = try page(section)
            if section.removable {
                let payload = try ReaderAccountOperation.remove(original, "23").payload(for: "12")
                XCTAssertEqual(payload.confirmed, true)
                XCTAssertEqual(payload.item, "23")
                XCTAssertThrowsError(try ReaderAccountOperation.remove(page(section, remove: false), "23").payload(for: "12"))
            } else { XCTAssertThrowsError(try ReaderAccountOperation.remove(original, "23").payload(for: "12")) }
            XCTAssertThrowsError(try ReaderAccountOperation.remove(original, "24").payload(for: "12"))
        }
    }

    func testOnlyKnownReaderDestinations() throws {
        XCTAssertEqual(try page(.bookmarks).items.first?.destination, .bookDetail(17))
        for target in ["https://example.invalid/threads/title.22/", "profile", "premium", "reader/12", "messages"] {
            XCTAssertNil(try page(.reactions, target: target).items.first?.destination)
        }
    }

    func testMenuSearchAndOptionalSections() {
        XCTAssertEqual(Set(ReaderAccountCard.all.map(\.id)).count, 22)
        let visible = ReaderAccountCard.filtered(group: 0, query: "", allowed: ["signature"], canEdit: false)
        XCTAssertFalse(visible.contains { $0.id == "details" || $0.id == "applications" })
        XCTAssertTrue(visible.contains { $0.id == "signature" })
        let search = AccountL10n.text("privacy.title").uppercased(with: Locale(identifier: "tr_TR"))
        XCTAssertTrue(ReaderAccountCard.filtered(group: 1, query: search, allowed: nil, canEdit: true).contains { $0.id == "privacy" })
        XCTAssertTrue(ReaderAccountCard.filtered(group: 2, query: "", allowed: nil, canEdit: true).allSatisfy { $0.group == 2 })
        for item in ReaderAccountCard.all {
            for key in ["title", "desc", "action"].map({ item.id + "." + $0 }) { XCTAssertNotEqual(AccountL10n.text(key), key) }
        }
    }

    func testDirectoryArtAndSlugs() {
        for kind in DirectoryKind.allCases {
            let entries = WinterDirectoryPick.entries(kind)
            XCTAssertEqual(entries.count, 14)
            XCTAssertEqual(Set(entries.map(\.id)).count, entries.count)
            for entry in entries {
                XCTAssertFalse(entry.item.slug.isEmpty)
                // Android uses a monogram for the one editorial author with no photo.
                let expected = entry.item.slug == "a-m-celal-sengor" ? 0 : (kind == .author ? 1 : 3)
                XCTAssertEqual(entry.images.count, expected)
                XCTAssertTrue(entry.images.allSatisfy { $0.hasPrefix("https://ekitapligim.com/data/books/") })
            }
        }
    }

    func testMediaDeletionUsesAuthenticatedDeleteWithNoBody() {
        for kind in ProfileImageKind.allCases {
            let endpoint = APIEndpoint.removeProfileImage(kind: kind)
            XCTAssertEqual(endpoint.method, .delete)
            XCTAssertEqual(endpoint.path, "me/" + kind.rawValue)
            XCTAssertTrue(endpoint.requiresAuthentication)
            XCTAssertNil(endpoint.body)
        }
    }
}

private actor AccountSessionStub: SessionTokenManaging {
    func accessToken() -> String? { nil }
    func loadSession() -> Session? { nil }
    func save(session: Session) {}
    func clear() {}
    func replaceSession(_ session: Session?, ifMatching expected: Session) -> Bool { false }
}
