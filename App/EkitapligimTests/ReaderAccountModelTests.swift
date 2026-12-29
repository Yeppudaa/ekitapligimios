import XCTest
import EkitapligimCore
@testable import Ekitapligim

@MainActor
final class ReaderAccountModelTests: XCTestCase {
    func testConflictKeepsDraftAndReloadRestoresServerVersion() async throws {
        let service = ReaderAccountFixture()
        let model = ReaderAccountModel(service: service, owner: "12", section: .privacy)
        await model.load()
        model.edit("unexpected", "1")
        XCTAssertFalse(model.dirty)
        model.edit("visible", "0")
        XCTAssertTrue(model.dirty)
        await service.failNextSave()
        let saved = await model.save()
        XCTAssertFalse(saved)
        XCTAssertEqual(model.error, .conflict)
        XCTAssertEqual(model.values["visible"], "0")
        XCTAssertNil(model.notice)
        XCTAssertTrue(model.dirty)
        await model.load()
        XCTAssertNil(model.error)
        XCTAssertFalse(model.dirty)
        XCTAssertEqual(model.values["visible"], "1")
    }

    func testSaveUsesServerResponseAndDoesNotResubmit() async {
        let model = ReaderAccountModel(service: ReaderAccountFixture(), owner: "12", section: .privacy)
        await model.load()
        model.edit("visible", "0")
        let saved = await model.save()
        XCTAssertTrue(saved)
        XCTAssertEqual(model.page?.values["visible"], "0")
        XCTAssertFalse(model.dirty)
        XCTAssertEqual(model.notice, "saved")
        let repeated = await model.save()
        XCTAssertFalse(repeated)
    }

    func testRemovingLastItemReturnsToPreviousPage() async throws {
        let model = ReaderAccountModel(service: ReaderAccountFixture(), owner: "12", section: .following)
        await model.load(2)
        let row = try XCTUnwrap(model.page?.items.first)
        let removed = await model.remove(row)
        XCTAssertTrue(removed)
        XCTAssertEqual(model.page?.page, 1)
        XCTAssertEqual(model.page?.items.first?.id, "51")
        XCTAssertEqual(model.notice, "done")
        XCTAssertFalse(model.busy)
    }
}

private actor ReaderAccountFixture: ReaderAccountServing {
    private var conflict = false
    func failNextSave() { conflict = true }
    func options(owner: String) async throws -> Set<String> { [] }
    func request(owner: String, operation: ReaderAccountOperation) async throws -> ReaderAccountPageDTO {
        let section: ReaderSetting
        var page = 1
        var fields = [String: String]()
        var items = [[String: Any]]()
        switch operation {
        case let .read(requested, number):
            section = requested
            page = number
            if requested == .privacy { fields = ["visible": "1"] }
            if requested == .following {
                items = [["id": String(50 + number), "title": "Test", "body": "", "target": "", "remove": true]]
            }
        case let .save(original, changes):
            if conflict { conflict = false; throw ReaderAccountError.conflict }
            section = original.section
            fields = changes
        case let .remove(original, _):
            section = original.section
            page = original.page
        }
        let result: [String: Any] = [
            "owner": owner, "section": section.rawValue, "page": page,
            "items": items, "values": fields, "more": false
        ]
        return try JSONDecoder().decode(ReaderAccountPageDTO.self, from: JSONSerialization.data(withJSONObject: result))
    }
}
