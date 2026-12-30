import Foundation
import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import EkitapligimCore

final class CatalogSuggestionTests: XCTestCase {
    private func decode(_ json: String) throws -> CatalogSearchPageDTO {
        try JSONDecoder.ekitapligim.decode(CatalogSearchPageDTO.self, from: Data(json.utf8))
    }

    func testTwoEditionsCorrectionAndDirectoryLinks() throws {
        let book = #"{"id":"2208","title":"Gizli Anların Yolcusu","author":"Ayşe Kulin","publisher":"Everest","isbn":"9786051416595","category":"Edebiyat","language":"Türkçe","publish_year":"2013","description":"","cover_url":"","pdf_url":"","page_count":230,"is_premium_only":false}"#
        let other = book.replacingOccurrences(of: "2208", with: "59719")
        let data = try decode("""
        {"version":1,"corrected":"gizli anlarin yolcusu","books":[\(book),\(other)],
        "pagination":{"page":1,"pages":2,"per_page":2,"total":3},
        "authors":[{"name":"Ayşe Kulin","count":40,"url":"/mobil-arama/book-authors/ayse-kulin/"}],
        "publishers":[{"name":"Everest","count":1,"url":"/mobil-arama/book-publishers/everest/"}]}
        """)
        XCTAssertEqual(data.page.books.map(\.id), ["2208", "59719"])
        XCTAssertEqual(data.page.lastPage, 2)
        XCTAssertEqual(data.termForNextPage(original: "gizli anlarin yolcusuu"), "gizli anlarin yolcusu")
        XCTAssertEqual(data.authors.first?.slug, "ayse-kulin")
        XCTAssertEqual(data.authors.first?.bookCount, 40)
        XCTAssertEqual(data.publishers.first?.slug, "everest")
        XCTAssertTrue(DirectoryFilter(query: "kulin ayse").matches(try XCTUnwrap(data.authors.first)))
        XCTAssertEqual(DirectoryFilter(query: "yarros rebecca").remoteQuery, "rebecca")
    }

    func testPublicRequestPreservesSearchAndAppliesFiltersAcrossPages() throws {
        let repo = CatalogSearchRepository(webBaseURL: try XCTUnwrap(URL(string: "https://example.com/site/")))
        XCTAssertNil(repo.request(for: "  a "))
        XCTAssertNil(repo.request(for: "kitap", page: 0))
        var selection = CatalogSelection()
        selection.order = .downloads
        selection.length = .long
        let request = try XCTUnwrap(repo.request(for: " Ayşe +  Kulin & ı ", page: 2, category: "7", selection: selection))
        XCTAssertFalse(request.httpShouldHandleCookies)
        XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
        let url = try XCTUnwrap(request.url)
        XCTAssertEqual(url.path, "/site/mobil-arama")
        XCTAssertTrue(url.absoluteString.contains("%2B"))
        let items = try XCTUnwrap(URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems)
        XCTAssertEqual(Dictionary(uniqueKeysWithValues: items.map { ($0.name, $0.value ?? "") }),
                       ["q":"Ayşe + Kulin & ı", "page":"2", "per_page":"30", "order":"3", "length":"2", "category":"7"])
    }

    func testCatalogRoutingPreservesBrowsingAndExplicitFieldFilters() {
        XCTAssertFalse(CatalogQuery(text: "  ").usesIndex)
        XCTAssertTrue(CatalogQuery(text: "a").tooShort)
        let search = CatalogQuery(text: "gizli anların", filters: CatalogFilters(categoryID: "7", order: "popular"))
        XCTAssertTrue(search.usesIndex)
        XCTAssertEqual(search.selection.order, .downloads)
        XCTAssertTrue(CatalogQuery(text: "978-975-434-531-5").usesIndex)
        var filters = CatalogFilters()
        filters.author = "Ayşe Kulin"
        XCTAssertFalse(CatalogQuery(text: "gizli", filters: filters).usesIndex)
        var selection = CatalogSelection()
        selection.length = .long
        XCTAssertNotEqual(search, CatalogQuery(text: "gizli anların", filters: search.filters, selection: selection))
        XCTAssertEqual(CatalogQuery(text: "", selection: selection), CatalogQuery(text: ""))
    }

    func testHTTPFailureAndStalePageCannotLookLikeEmptyResults() async throws {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [SearchFixtureProtocol.self]
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }
        let base = try XCTUnwrap(URL(string: "https://example.com/"))
        let repository = CatalogSearchRepository(webBaseURL: base, session: session)
        let empty = try await repository.search("empty")
        XCTAssertTrue(empty.page.books.isEmpty)
        for (query, page) in [("unavailable", 1), ("stale", 2)] {
            do {
                _ = try await repository.search(query, page: page)
                XCTFail("An unavailable or stale page must be retried")
            } catch let error as URLError {
                XCTAssertEqual(error.code, .badServerResponse)
            }
        }
    }

    func testEmptySearchIsDistinctFromMalformedOrPartialResponse() throws {
        let json = #"{"version":1,"books":[],"pagination":{"page":1,"pages":1,"per_page":30,"total":0}}"#
        let empty = try decode(json)
        XCTAssertEqual(empty.page.totalBooks, 0)
        XCTAssertEqual(empty.termForNextPage(original: "none"), "none")
        XCTAssertThrowsError(try decode(json.replacingOccurrences(of: ":0", with: ":1")))
        XCTAssertThrowsError(try decode(json.replacingOccurrences(of: "[]", with: "[{}]")))
        XCTAssertThrowsError(try decode(json.replacingOccurrences(of: "version\":1", with: "version\":2")))
        XCTAssertThrowsError(try decode("{}"))
    }

    func testISBNAndQueryNormalization() {
        XCTAssertEqual(CatalogSearchText.term("978-975-434-531-5"), "9789754345315")
        XCTAssertEqual(CatalogSearchText.term(" 978 975 434 531 5 "), "9789754345315")
        XCTAssertEqual(CatalogSearchText.term("ISBN-13: 978-975-434-531-5"), "9789754345315")
        XCTAssertEqual(CatalogSearchText.term(" 0-306-40615-x "), "030640615X")
        XCTAssertEqual(CatalogSearchText.term(" Suç\nve   Ceza "), "Suç ve Ceza")
        XCTAssertEqual(CatalogSearchText.term(String(repeating: "ş", count: 170)).count, 160)
    }

    func testHighlightUsesOriginalTurkishGraphemesAndCorrectedWords() {
        func matches(_ text: String, _ query: String) -> [String] {
            CatalogSearchText.highlights(in: text, query: query).map { String(text[$0]) }
        }
        XCTAssertEqual(matches("Gizli Anların Yolcusu", "gizli anlarin yolcusu"), ["Gizli", "Anların", "Yolcusu"])
        XCTAssertEqual(matches("İş Bankası", "is ban"), ["İş", "Ban"])
        XCTAssertEqual(matches("Işık, Çığ Öyküsü", "isik cig oykusu"), ["Işık", "Çığ", "Öyküsü"])
        XCTAssertEqual(matches("Rebecca Yarros", "yarros rebecca"), ["Rebecca", "Yarros"])
        XCTAssertEqual(matches("🕯️ Şeker Portakalı", "seker portakali"), ["Şeker", "Portakalı"])
    }
}

private final class SearchFixtureProtocol: URLProtocol, @unchecked Sendable {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url,
              let response = HTTPURLResponse(url: url, statusCode: url.query?.contains("q=unavailable") == true ? 503 : 200,
                                             httpVersion: nil, headerFields: ["Content-Type": "application/json"]) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let json = #"{"version":1,"books":[],"pagination":{"page":1,"pages":1,"per_page":30,"total":0}}"#
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(json.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
