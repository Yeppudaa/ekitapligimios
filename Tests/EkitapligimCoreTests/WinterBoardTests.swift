import Foundation
import XCTest
@testable import EkitapligimCore

final class WinterBoardTests: XCTestCase {
    func testBoardOrdersAndSearch() throws {
        let data = Data("""
        [{"id":"3","title":"Son","created_at":90,"vote_count":1,"status":"ACQUIRED"},
         {"id":"2","title":"Yeni","created_at":60,"isbn":97812345,"vote_count":3},
         {"id":"4","title":"Eski","created_at":40,"vote_count":3},
         {"id":"1","author":"Ayla","created_at":20,"vote_count":5,"status":"REJECTED"}]
        """.utf8)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let rows = try decoder.decode([BookRequestDTO].self, from: data)
        XCTAssertEqual(RequestBoardOrder.featured.entries(rows, status: "", query: "").map(\.id), ["2","4","1","3"])
        XCTAssertEqual(RequestBoardOrder.newest.entries(rows, status: "", query: "").first?.id, "3")
        XCTAssertEqual(RequestBoardOrder.votes.entries(rows, status: "", query: "").first?.id, "1")
        XCTAssertEqual(RequestBoardOrder.newest.entries(rows, status: "PENDING", query: " 978 ").map(\.id), ["2"])
        XCTAssertTrue(RequestBoardOrder.featured.entries(rows, status: "ACQUIRED", query: "Ayla").isEmpty)
        // A promoted request leads every order, but only while it is pending.
        for order in RequestBoardOrder.allCases {
            XCTAssertEqual(order.entries(rows, status: "", query: "", promoted: ["4", "1"]).first?.id, "4")
        }
    }

    func testCatalogLengthSortAndSearch() {
        func book(_ id: String, _ title: String, pages: Int, publisher: String = "", isbn: String = "",
                  rating: Double? = nil, downloads: Int? = nil) -> BookDTO {
            BookDTO(id: id, title: title, author: "", publisher: publisher, isbn: isbn, category: "",
                    language: "", publishYear: "", description: "", coverUrl: "", pdfUrl: "",
                    pageCount: pages, isPremiumOnly: false, viewCount: nil, downloadCount: downloads,
                    reactionScore: nil, rating: rating, fileType: nil)
        }
        let input = [book("1", "B", pages: 200, publisher: "Ada", rating: 4, downloads: 9),
                     book("2", "A", pages: 201, isbn: "978123", rating: 5, downloads: 1),
                     book("3", "C", pages: 0)]
        var selection = CatalogSelection()
        let editions = [book("2208", "Gizli Anların Yolcusu", pages: 240),
                        book("59719", "Gizli Anların Yolcusu", pages: 265)]
        XCTAssertEqual(selection.serverResults(editions), editions)
        XCTAssertEqual(selection.books(input, query: ""), input)
        selection.length = .short
        XCTAssertEqual(selection.books(input, query: "").map(\.id), ["1"])
        selection.length = .long
        XCTAssertEqual(selection.books(input, query: "").map(\.id), ["2"])
        selection.length = .any
        selection.order = .title
        XCTAssertEqual(selection.books(input, query: "").map(\.id), ["2","1","3"])
        selection.order = .rating
        XCTAssertEqual(selection.books(input, query: "").first?.id, "2")
        selection.order = .downloads
        XCTAssertEqual(selection.books(input, query: "").first?.id, "1")
        XCTAssertEqual(selection.books(input, query: "ada").map(\.id), ["1"])
        XCTAssertEqual(selection.books(input, query: "978").map(\.id), ["2"])
    }

    func testFeedPriorityAndMatching() throws {
        let data = Data("""
        [{"id":"1","type":"audio_play","requestId":1,"book":{"id":"1"}},
         {"id":"2","type":"vote","requestId":"3","book":{"id":"1"}},
         {"id":"3","type":"download","book":{"id":"2","author":"Ada"}},
         {"id":"4","type":"social_post","actor":{"id":"5","username":"Oya"},"book":{"id":"3"}}]
        """.utf8)
        let items = try JSONDecoder().decode([LiveActivityItemDTO].self, from: data)
        XCTAssertEqual(items.map(\.feedGroup), [.audio, .requests, .print, .community])
        XCTAssertTrue(ActivityFeedGroup.all.matches(items[2], query: " ada "))
        XCTAssertTrue(ActivityFeedGroup.community.matches(items[3], query: "Oya"))
        XCTAssertFalse(ActivityFeedGroup.print.matches(items[3], query: "Oya"))
    }
}
