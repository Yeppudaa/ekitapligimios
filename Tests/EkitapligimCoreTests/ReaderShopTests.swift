import XCTest
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif
@testable import EkitapligimCore

final class ReaderShopTests: XCTestCase {
    private let root = URL(string: "https://ekitapligim.com/")!
    override func tearDown() { ShopStubProtocol.handler = nil; super.tearDown() }

    private func repository(tokens: ShopTestTokens = ShopTestTokens(),
                            refresh: @escaping @Sendable (String) async throws -> Void = { _ in }) -> ReaderShopRepository {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ShopStubProtocol.self]
        return ReaderShopRepository(webBaseURL: root, tokens: tokens, session: URLSession(configuration: configuration), refresh: refresh)
    }
    private func step(_ url: String, from: String? = "https://ekitapligim.com/magaza/", promotion: Bool = false) -> ReaderShopStep {
        ReaderShopPolicy.step(to: URL(string: url)!, from: from.flatMap(URL.init(string:)), root: root, promotion: promotion)
    }

    func testSignedOutSummaryKeepsNothingPersonal() {
        let own = ShopSummary(owner: "7", coins: 63, giftCoins: 13, items: 2, pins: ["55"], frames: [27: "a.webp"],
                              looks: [ReaderLook(id: 27)], daily: DailyCoin(day: 2, amount: 3, claimed: false))
        XCTAssertEqual(own.signedOut, ShopSummary(owner: "0", giftCoins: 0, items: 0, pins: ["55"], frames: [27: "a.webp"]))
    }

    func testShopTextsExistInBothLanguages() throws {
        func table(_ language: String) throws -> [String: String] {
            let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
                .appendingPathComponent("Sources/EkitapligimCore/Resources/\(language).lproj/Shop.strings")
            let pattern = try NSRegularExpression(pattern: #"^"([^"]+)" = "(.+)";$"#, options: .anchorsMatchLines)
            let text = try String(contentsOf: url, encoding: .utf8).replacingOccurrences(of: "\r\n", with: "\n")
            let source = text as NSString
            return pattern.matches(in: text, range: NSRange(location: 0, length: source.length)).reduce(into: [:]) {
                $0[source.substring(with: $1.range(at: 1))] = source.substring(with: $1.range(at: 2))
            }
        }
        let turkish = try table("tr"), english = try table("en")
        XCTAssertGreaterThan(turkish.count, 40)
        XCTAssertEqual(Set(turkish.keys), Set(english.keys))
        for (key, value) in turkish {
            XCTAssertEqual(value.components(separatedBy: "$@").count + value.components(separatedBy: "%@").count,
                           (english[key] ?? "").components(separatedBy: "$@").count + (english[key] ?? "").components(separatedBy: "%@").count, key)
        }
    }

    func testSummaryKeepsOnlySafePicturesAndReadsWallet() async throws {
        ShopStubProtocol.handler = { request in
            XCTAssertEqual(request.url?.path.trimmingCharacters(in: CharacterSet(charactersIn: "/")), "mobil-magaza")
            XCTAssertEqual(request.url?.query, "ozet=1")
            XCTAssertEqual(request.value(forHTTPHeaderField: "Authorization"), "Bearer ms_at_fixture")
            return (200, """
            {"owner":"7","jeton":63,"hediye":13,"urun":2,"pins":[55,"41"],"vitrin":true,
            "cerceveler":{"204":"magaza/a-b_1.webp","27":"https://x.test/a.webp","28":"../../a.webp"},
            "gunluk":{"gun":2,"alindi":false,"korundu":true,"miktar":3},
            "gorunum":[{"id":204,"title":"Ejder"},{"id":0,"title":"Hediye önerileri"},{"id":24,"title":"Stil","choice":"17"}]}
            """)
        }
        let summary = try await repository().summary().summary
        XCTAssertEqual(summary.owner, "7")
        XCTAssertEqual(summary.coins, 63)
        XCTAssertEqual(summary.giftCoins, 13)
        XCTAssertEqual(summary.pins, ["55", "41"])
        XCTAssertEqual(summary.frames, [204: "magaza/a-b_1.webp"])
        XCTAssertEqual(summary.daily, DailyCoin(day: 2, amount: 3, claimed: false, saved: true))
        XCTAssertEqual(summary.looks?.count, 3)
        XCTAssertEqual(summary.looks?.frame?.id, 204)
        XCTAssertEqual(summary.looks?.nameStyle?.id, 17)
    }

    func testGuestSummaryHasNoWalletAndNoToken() async throws {
        ShopStubProtocol.handler = { request in
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
            return (200, "{\"owner\":\"0\",\"pins\":[],\"cerceveler\":[]}")
        }
        let summary = try await repository(tokens: ShopTestTokens(token: nil)).summary().summary
        XCTAssertNil(summary.coins)
        XCTAssertNil(summary.looks)
        XCTAssertTrue(summary.frames.isEmpty)
    }

    func testLooksTravelTogetherAndEmptyAnswerIsNotAnError() async throws {
        ShopStubProtocol.handler = { request in
            XCTAssertEqual(request.url?.path, "/magaza/looks.php")
            XCTAssertNil(request.value(forHTTPHeaderField: "Authorization"))
            return (200, "{\"jeton\":5,\"12\":[{\"id\":24,\"title\":\"S\"}]}")
        }
        let found = try await repository().looks(userIDs: ["12", "13", "0", "x"])
        XCTAssertEqual(found["12"]?.nameStyle?.id, 15)
        XCTAssertEqual(found["13"], [])
        XCTAssertNil(found["0"])
        ShopStubProtocol.handler = { _ in (200, "[]") }
        let empty = try await repository().looks(userIDs: ["12"])
        XCTAssertEqual(empty["12"], [])
    }

    func testSignalAndDailyArePostsAndRefreshOnce() async throws {
        let tokens = ShopTestTokens(), log = ShopRequestLog()
        let shop = repository(tokens: tokens, refresh: { _ in await tokens.rotate() })
        ShopStubProtocol.handler = { request in
            log.append((request.httpMethod ?? "") + " " + (request.url?.query ?? ""))
            guard request.value(forHTTPHeaderField: "Authorization") == "Bearer ms_at_rotated" else { return (401, "{}") }
            if request.url?.query?.contains("al=1") == true {
                return (200, "{\"streak\":4,\"amount\":4,\"claimed\":true,\"balance\":67,\"hediye\":17}")
            }
            return (200, "{\"last\":305,\"news\":[{\"title\":\"Yorum\",\"amount\":10,\"waits\":true}],\"balance\":63,\"hediye\":13}")
        }
        let reply = try await shop.signal(since: 300)
        XCTAssertEqual(reply, RewardReply(last: 305, news: [RewardNews(title: "Yorum", amount: 10, waits: true)], coins: 63, giftCoins: 13))
        XCTAssertEqual(log.values, ["POST nabiz=1&since=300", "POST nabiz=1&since=300"])
        let taken = try await shop.takeDaily()
        XCTAssertEqual(taken.daily, DailyCoin(day: 4, amount: 4, claimed: true, justTaken: true))
        XCTAssertEqual(taken.giftCoins, 17)
    }

    func testVoteReadsRewardsAndWriters() async throws {
        ShopStubProtocol.handler = { request in
            XCTAssertEqual(request.url?.query, "puan=15443")
            return (200, "{\"puan\":4,\"ortalama\":\"4.00\",\"sayi\":1,\"yorumOdulu\":10,\"yorumBoyu\":50,\"yazarlar\":{\"38391\":{\"id\":\"7\",\"foto\":\"\"}}}")
        }
        let vote = try await repository().vote(bookID: 15443)
        XCTAssertEqual(vote.own, 4)
        XCTAssertEqual(vote.average, 4)
        XCTAssertEqual(vote.commentLength, 50)
        XCTAssertEqual(vote.writers["38391"]?.userID, "7")
        XCTAssertEqual(vote.voteReward, 0)
    }

    func testBridgeKeepsTheTokenOutOfTheAddress() async throws {
        let opened = try await repository().pageRequest(page: "magaza/?urun=36", renew: true)
        XCTAssertTrue(opened.usesBridge)
        XCTAssertEqual(opened.request.value(forHTTPHeaderField: "Authorization"), "Bearer ms_at_fixture")
        XCTAssertFalse(opened.request.url!.absoluteString.contains("ms_at_"))
        let query = URLComponents(url: opened.request.url!, resolvingAgainstBaseURL: false)?.queryItems
        XCTAssertEqual(query, [URLQueryItem(name: "git", value: "magaza/?urun=36")])
        let again = try await repository().pageRequest(page: "magaza/?urun=36", renew: false)
        XCTAssertFalse(again.usesBridge)
        XCTAssertEqual(again.request.url?.absoluteString, "https://ekitapligim.com/magaza/?urun=36")
        XCTAssertNil(again.request.value(forHTTPHeaderField: "Authorization"))
        let member = try await repository().pageRequest(page: "members/7/", renew: false)
        XCTAssertEqual(member.request.url?.path.contains("members/7"), true)
    }

    func testUnknownPagesFallBackToTheShopFront() {
        for page in ["magaza/", "magaza/cuzdan/", "magaza/premium/", "magaza/kazan/", "magaza/?hediye=%C3%96mer", "book-requests/?oneCikar=55"] {
            XCTAssertEqual(ReaderShopPolicy.safePage(page), page)
        }
        for page in ["", "admin.php", "magaza/../admin.php", "https://x.test/", "magaza/?a=<b>", "book-requests/?oneCikar=0"] {
            XCTAssertEqual(ReaderShopPolicy.safePage(page), "magaza/")
        }
    }

    func testShopAndPaymentStayWhileOtherPagesOpenNatively() {
        XCTAssertEqual(step("https://ekitapligim.com/magaza/cuzdan/?jetonDonus=a"), .stay)
        XCTAssertEqual(step("https://ekitapligim.com/"), .native(.home))
        XCTAssertEqual(step("https://ekitapligim.com/login/"), .native(.login))
        XCTAssertEqual(step("https://ekitapligim.com/kullanicilar/okur.12/"), .native(.member(12)))
        XCTAssertEqual(step("https://ekitapligim.com/book-requests/"), .native(.requests))
        XCTAssertEqual(step("https://sandbox-cpp.iyzipay.com/?token=a"), .stay)
        XCTAssertEqual(step("https://banka.example/3d", from: "https://api.iyzico.com/x"), .stay)
        XCTAssertEqual(step("https://banka.example/3d"), .outside(URL(string: "https://banka.example/3d")!))
        XCTAssertEqual(step("https://iyzipay.com.example/x"), .outside(URL(string: "https://iyzipay.com.example/x")!))
        XCTAssertEqual(step("http://ekitapligim.com/magaza/"), .refuse)
        XCTAssertEqual(step("javascript:alert(1)"), .refuse)
        XCTAssertEqual(step("https://ekitapligim.com/book-requests/", promotion: true), .close)
        XCTAssertEqual(step("https://ekitapligim.com/book-requests/?oneCikar=5", promotion: true), .stay)
    }

    func testGoingBackSkipsFinishedPayments() {
        let urls = ["https://ekitapligim.com/magaza/", "https://sandbox-cpp.iyzipay.com/a", "https://ekitapligim.com/magaza/cuzdan/?jetonDonus=x"].map { URL(string: $0)! }
        XCTAssertEqual(ReaderShopPolicy.backSteps(urls, root: root), -3)
        XCTAssertEqual(ReaderShopPolicy.backSteps(Array(urls.prefix(1)), root: root), -1)
        XCTAssertEqual(ReaderShopPolicy.backSteps([], root: root), 0)
    }

    func testShopNotificationsAndLinksOpenTheSamePageAsTheWebsite() {
        let parser = DeepLinkParser()
        func open(_ action: String) -> AppRoute? {
            parser.parseNotification(appRoute: "member/5", targetURL: "https://ekitapligim.com/members/a.5/", contentID: 5, type: "user", action: action, actorUserID: 5)
        }
        XCTAssertEqual(open("ek_shop_gift"), .shop(page: "magaza/?hediyelerim"))
        XCTAssertEqual(open("ek_shop_paired"), .shop(page: "magaza/?ortaklik"))
        XCTAssertEqual(open("ek_shop_jeton"), .shop(page: "magaza/cuzdan/"))
        XCTAssertEqual(open("ek_shop_vip"), .requests)
        XCTAssertEqual(open("following"), .member(5))
        XCTAssertEqual(parser.parse("https://ekitapligim.com/magaza/"), .shop(page: "magaza/"))
        XCTAssertEqual(parser.parse("https://ekitapligim.com/magaza/cuzdan/"), .shop(page: "magaza/cuzdan/"))
        XCTAssertEqual(parser.parse("https://ekitapligim.com/magaza/?urun=36"), .shop(page: "magaza/?urun=36"))
        XCTAssertEqual(parser.parse("https://ekitapligim.com/magaza/x/"), .shop(page: "magaza/"))
    }

    func testMinutesCountOnlyWhileTheReaderIsThere() {
        let now = Date()
        XCTAssertTrue(ReaderActivityPolicy.counts(now: now, touched: now.addingTimeInterval(-170), reading: false, playing: false))
        XCTAssertFalse(ReaderActivityPolicy.counts(now: now, touched: now.addingTimeInterval(-190), reading: false, playing: false))
        XCTAssertTrue(ReaderActivityPolicy.counts(now: now, touched: now.addingTimeInterval(-290), reading: true, playing: false))
        XCTAssertTrue(ReaderActivityPolicy.counts(now: now, touched: .distantPast, reading: false, playing: true))
        XCTAssertEqual(ReaderActivityPolicy.day(Date(timeIntervalSince1970: 1_798_836_000)), "2027-01-01")
        XCTAssertEqual(ReaderActivityPolicy.day(Date(timeIntervalSince1970: 1_798_837_200)), "2027-01-02")
    }
}

private actor ShopTestTokens: SessionTokenManaging {
    var session: Session?
    init(token: String? = "ms_at_fixture") { session = token.map { Session(accessToken: $0, refreshToken: "fixture", username: "reader") } }
    func rotate() { session = Session(accessToken: "ms_at_rotated", refreshToken: "fixture", username: "reader") }
    func switchAccount() { session = Session(accessToken: "ms_at_other", refreshToken: "fixture", username: "other") }
    func accessToken() async throws -> String? { session?.accessToken }
    func loadSession() async throws -> Session? { session }
    func save(session: Session) async throws { self.session = session }
    func clear() async throws { session = nil }
    func replaceSession(_ session: Session?, ifMatching expected: Session) async throws -> Bool {
        guard self.session == expected else { return false }
        self.session = session
        return true
    }
}

private final class ShopRequestLog: @unchecked Sendable {
    private let lock = NSLock()
    private var requests: [String] = []
    var values: [String] { lock.lock(); defer { lock.unlock() }; return requests }
    func append(_ value: String) { lock.lock(); defer { lock.unlock() }; requests.append(value) }
}

private final class ShopStubProtocol: URLProtocol, @unchecked Sendable {
    static var handler: ((URLRequest) -> (Int, String))?
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        guard let handler = Self.handler, let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL)); return
        }
        let (status, body) = handler(request)
        guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: ["Content-Type": "application/json"]) else { return }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(body.utf8)); client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() {}
}
