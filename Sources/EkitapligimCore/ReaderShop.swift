import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// One product a reader is wearing. The shop on the website is the only source of truth.
public struct ReaderLook: Equatable, Sendable {
    public let id: Int
    public let title: String
    public let scene: String
    public let choice: String
    public let image: String

    public init(id: Int, title: String = "", scene: String = "", choice: String = "", image: String = "") {
        self.id = id
        self.title = title
        self.scene = scene
        self.choice = choice
        self.image = image
    }

    static func list(_ value: Any?) -> [ReaderLook] {
        (value as? [[String: Any]] ?? []).compactMap { row in
            guard let id = ReaderShopJSON.int(row["id"]), id >= 0 else { return nil }
            return ReaderLook(id: id, title: ReaderShopJSON.text(row["title"]), scene: ReaderShopJSON.text(row["scene"]),
                              choice: ReaderShopJSON.text(row["choice"]), image: ReaderShopJSON.text(row["image"]))
        }
    }
}

public extension Array where Element == ReaderLook {
    var frame: ReaderLook? { first { (27...35).contains($0.id) || (203...218).contains($0.id) } }

    /// Product 24 lets the member switch between the lettering styles; its choice holds the picked style.
    var nameStyle: ReaderLook? {
        if let studio = first(where: { $0.id == 24 }) {
            let picked = Int(studio.choice).flatMap { (13...23).contains($0) ? $0 : nil } ?? 15
            return ReaderLook(id: picked, title: studio.title)
        }
        return first { (13...23).contains($0.id) }
    }

    var portrait: ReaderLook? { first { !$0.image.isEmpty && $0.id != 41 && (25...38).contains($0.id) } }
    var film: ReaderLook? { first { $0.id == 41 && !$0.image.isEmpty } }
    var cover: ReaderLook? {
        first { (219...226).contains($0.id) } ?? first { (101...106).contains($0.id) } ?? first { (39...40).contains($0.id) }
    }
}

/// Today's Jeton in the seven day series. `justTaken` is set only after this phone took it.
public struct DailyCoin: Equatable, Sendable {
    public let day: Int
    public let amount: Int
    public let claimed: Bool
    public let saved: Bool
    public let justTaken: Bool

    public init(day: Int, amount: Int, claimed: Bool, saved: Bool = false, justTaken: Bool = false) {
        self.day = day
        self.amount = amount
        self.claimed = claimed
        self.saved = saved
        self.justTaken = justTaken
    }

    /// The card stays away once today's Jeton was taken elsewhere.
    public var isOnOffer: Bool { !claimed && amount > 0 || justTaken }
}

public struct RewardNews: Equatable, Sendable {
    public let title: String
    public let amount: Int
    public let waits: Bool
}

public struct RewardReply: Equatable, Sendable {
    public let last: Int
    public let news: [RewardNews]
    public let coins: Int?
    public let giftCoins: Int?
}

/// The member's own vote, the average, possible rewards and the people behind the latest comments.
public struct BookVote: Equatable, Sendable {
    public struct Writer: Equatable, Sendable {
        public let userID: String
        public let photo: String
    }

    public var own = 0
    public var average = 0.0
    public var count = 0
    public var voteReward = 0
    public var commentReward = 0
    public var commentLength = 0
    /// Post id to member.
    public var writers: [String: Writer] = [:]

    public init() {}

    static func read(_ json: [String: Any]) -> BookVote {
        var vote = BookVote()
        vote.own = min(5, max(0, ReaderShopJSON.int(json["puan"]) ?? 0))
        vote.average = min(5, max(0, ReaderShopJSON.number(json["ortalama"]) ?? 0))
        vote.count = ReaderShopJSON.count(json["sayi"])
        vote.voteReward = ReaderShopJSON.count(json["puanOdulu"])
        vote.commentReward = ReaderShopJSON.count(json["yorumOdulu"])
        vote.commentLength = ReaderShopJSON.count(json["yorumBoyu"])
        for (post, value) in json["yazarlar"] as? [String: Any] ?? [:] {
            guard let row = value as? [String: Any] else { continue }
            vote.writers[post] = Writer(userID: ReaderShopJSON.text(row["id"]), photo: ReaderShopJSON.text(row["foto"]))
        }
        return vote
    }
}

public struct ShopSummary: Equatable, Sendable {
    public var owner: String
    public var coins: Int?
    public var giftCoins: Int
    public var items: Int
    /// Requests promoted with Jeton.
    public var pins: Set<String>
    /// Frame number to a picture below the site root.
    public var frames: [Int: String]
    public var looks: [ReaderLook]?
    public var daily: DailyCoin?

    /// What a guest may keep: promoted requests and frame pictures belong to nobody.
    public var signedOut: ShopSummary { ShopSummary(owner: "0", giftCoins: 0, items: 0, pins: pins, frames: frames) }

    static func read(_ json: [String: Any]) -> ShopSummary? {
        let owner = ReaderShopJSON.text(json["owner"])
        guard !owner.isEmpty else { return nil }
        var frames: [Int: String] = [:]
        for (key, value) in json["cerceveler"] as? [String: Any] ?? [:] {
            // Pictures always come from our own site; an unexpected path is never requested.
            let path = ReaderShopJSON.text(value)
            guard let id = Int(key), !path.isEmpty, !path.contains(".."),
                  path.allSatisfy({ "abcdefghijklmnopqrstuvwxyz0123456789/._-".contains($0) }) else { continue }
            frames[id] = path
        }
        var daily: DailyCoin?
        if let row = json["gunluk"] as? [String: Any] {
            daily = DailyCoin(day: max(1, ReaderShopJSON.int(row["gun"]) ?? 1), amount: ReaderShopJSON.count(row["miktar"]),
                              claimed: ReaderShopJSON.flag(row["alindi"]), saved: ReaderShopJSON.flag(row["korundu"]))
        }
        return ShopSummary(owner: owner, coins: json["jeton"] == nil ? nil : ReaderShopJSON.count(json["jeton"]),
                           giftCoins: ReaderShopJSON.count(json["hediye"]), items: ReaderShopJSON.count(json["urun"]),
                           pins: Set((json["pins"] as? [Any] ?? []).map(ReaderShopJSON.text).filter { !$0.isEmpty }),
                           frames: frames, looks: json["gorunum"] is [Any] ? ReaderLook.list(json["gorunum"]) : nil, daily: daily)
    }
}

/// PHP sends numbers, numeric strings and booleans interchangeably.
enum ReaderShopJSON {
    static func object(_ data: Data) throws -> [String: Any] {
        let value = try JSONSerialization.jsonObject(with: data)
        if let object = value as? [String: Any] { return object }
        // PHP writes an empty object as an empty list.
        if let list = value as? [Any], list.isEmpty { return [:] }
        throw ReaderShopError.invalidResponse
    }
    static func text(_ value: Any?) -> String {
        if let value = value as? String { return value }
        if let value = value as? NSNumber { return value.stringValue }
        return ""
    }
    static func int(_ value: Any?) -> Int? {
        if let value = value as? NSNumber { return value.intValue }
        return (value as? String).flatMap { Int($0) }
    }
    static func number(_ value: Any?) -> Double? {
        if let value = value as? NSNumber { return value.doubleValue }
        return (value as? String).flatMap { Double($0) }
    }
    static func count(_ value: Any?) -> Int { max(0, int(value) ?? 0) }
    static func flag(_ value: Any?) -> Bool { (value as? Bool) ?? ((int(value) ?? 0) != 0) }
}

public enum ReaderShopError: Error, Equatable {
    case invalidResponse
    case authenticationRequired
    case server(Int)
}

/// Talks to the shop bridge with the app's own session. It reads shop data and reports activity; it never buys.
public final class ReaderShopRepository: Sendable {
    private let root: URL
    private let tokens: any SessionTokenManaging
    private let session: URLSession
    private let refresh: @Sendable (String) async throws -> Void

    public init(webBaseURL: URL, tokens: any SessionTokenManaging, session: URLSession? = nil,
                refresh: @escaping @Sendable (String) async throws -> Void) {
        root = webBaseURL
        self.tokens = tokens
        self.refresh = refresh
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCredentialStorage = nil
        configuration.urlCache = nil
        configuration.timeoutIntervalForResource = 30
        self.session = session ?? URLSession(configuration: configuration)
    }

    /// Wallet, promoted requests and the member's own collection. Safe to call for guests.
    public func summary() async throws -> (summary: ShopSummary, account: String?) {
        let (json, account) = try await call([URLQueryItem(name: "ozet", value: "1")], guest: true)
        guard let summary = ShopSummary.read(json) else { throw ReaderShopError.invalidResponse }
        return (summary, account)
    }

    /// Several members at once, so a list of avatars needs one request.
    public func looks(userIDs: [String]) async throws -> [String: [ReaderLook]] {
        let ids = userIDs.filter { (Int($0) ?? 0) > 0 }.prefix(80)
        guard !ids.isEmpty else { return [:] }
        var request = URLRequest(url: try url("magaza/looks.php", [URLQueryItem(name: "profile", value: "1"),
                                                                   URLQueryItem(name: "ids", value: ids.joined(separator: ","))]))
        request.httpShouldHandleCookies = false
        request.timeoutInterval = 25
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        let (data, response) = try await session.data(for: request)
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard code == 200 else { throw ReaderShopError.server(code) }
        let json = try ReaderShopJSON.object(data)
        return Dictionary(uniqueKeysWithValues: Set(ids).map { ($0, ReaderLook.list(json[$0])) })
    }

    public func vote(bookID: Int) async throws -> BookVote {
        BookVote.read(try await call([URLQueryItem(name: "puan", value: String(bookID))], guest: true).0)
    }

    /// One signal per minute of activity. The server measures the time and decides about rewards.
    public func signal(since: Int) async throws -> RewardReply {
        let json = try await call([URLQueryItem(name: "nabiz", value: "1"), URLQueryItem(name: "since", value: String(since))], post: true).0
        let news = (json["news"] as? [[String: Any]] ?? []).map {
            RewardNews(title: ReaderShopJSON.text($0["title"]), amount: ReaderShopJSON.count($0["amount"]), waits: ReaderShopJSON.flag($0["waits"]))
        }
        return RewardReply(last: ReaderShopJSON.int(json["last"]) ?? -1, news: news, coins: ReaderShopJSON.int(json["balance"]),
                           giftCoins: ReaderShopJSON.int(json["hediye"]))
    }

    public func takeDaily() async throws -> (daily: DailyCoin, coins: Int?, giftCoins: Int?) {
        let json = try await call([URLQueryItem(name: "al", value: "1")], post: true).0
        let daily = DailyCoin(day: max(1, ReaderShopJSON.int(json["streak"]) ?? 1), amount: ReaderShopJSON.count(json["amount"]),
                              claimed: true, justTaken: ReaderShopJSON.flag(json["claimed"]))
        return (daily, ReaderShopJSON.int(json["balance"]), ReaderShopJSON.int(json["hediye"]))
    }

    /// Opens a page as the signed-in member. The token travels in a header and never in the address.
    public func pageRequest(page: String, renew: Bool) async throws -> (request: URLRequest, usesBridge: Bool) {
        let direct = URLRequest(url: try ReaderShopPolicy.pageURL(page, root: root))
        guard renew, let token = try await tokens.loadSession()?.accessToken, token.hasPrefix("ms_at_") else { return (direct, false) }
        var request = URLRequest(url: try url("mobil-magaza/", [URLQueryItem(name: "git", value: page)]))
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        return (request, true)
    }

    private func url(_ path: String, _ query: [URLQueryItem]) throws -> URL {
        guard ReaderShopPolicy.isTrusted(root), var parts = URLComponents(url: root, resolvingAgainstBaseURL: false) else {
            throw APIClientError.invalidURL
        }
        parts.path = (parts.path.hasSuffix("/") ? parts.path : parts.path + "/") + path
        parts.queryItems = query
        // A plus sign in a query would reach PHP as a space.
        parts.percentEncodedQuery = parts.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        guard let url = parts.url else { throw APIClientError.invalidURL }
        return url
    }

    private func call(_ query: [URLQueryItem], post: Bool = false, guest: Bool = false) async throws -> ([String: Any], String?) {
        let account = try await tokens.loadSession()?.username
        for attempt in 0...1 {
            try Task.checkCancellation()
            let identity = try await tokens.loadSession()
            guard identity?.username == account else { throw CancellationError() }
            let token = identity.flatMap { $0.accessToken.hasPrefix("ms_at_") ? $0.accessToken : nil }
            guard token != nil || guest else { throw ReaderShopError.authenticationRequired }
            var request = URLRequest(url: try url("mobil-magaza/", query))
            request.httpMethod = post ? "POST" : "GET"
            request.httpShouldHandleCookies = false
            request.cachePolicy = .reloadIgnoringLocalCacheData
            request.timeoutInterval = 25
            request.setValue("application/json", forHTTPHeaderField: "Accept")
            if let token { request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization") }
            if post { request.httpBody = Data() }
            let (data, response) = try await session.data(for: request)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            if code == 401, let token, attempt == 0 {
                try await refresh(token)
                continue
            }
            guard code == 200 else {
                throw code == 401 ? ReaderShopError.authenticationRequired : ReaderShopError.server(code)
            }
            // An answer that arrives after signing out belongs to nobody.
            guard try await tokens.loadSession()?.username == identity?.username else { throw CancellationError() }
            return (try ReaderShopJSON.object(data), identity?.username)
        }
        throw ReaderShopError.authenticationRequired
    }
}

public enum ReaderShopStep: Equatable, Sendable {
    case stay
    case close
    case refuse
    case native(AppRoute)
    case outside(URL)
}

/// Which pages the shop screen may show. Every other page of the site has its own native screen.
public enum ReaderShopPolicy {
    public static let front = "magaza/"

    public static func isTrusted(_ root: URL) -> Bool {
        root.scheme == "https" && ["ekitapligim.com", "www.ekitapligim.com"].contains(root.host?.lowercased() ?? "")
            && root.user == nil && root.password == nil && root.port == nil
    }

    /// A page of the website's shop. Anything else falls back to the shop front.
    public static func safePage(_ page: String) -> String {
        let pattern = #"^(?:magaza/(?:(?:cuzdan|premium|kazan)/)?(?:\?[A-Za-z0-9_=&%.+-]{0,200})?|book-requests/\?oneCikar=[1-9][0-9]{0,9})$"#
        return page.range(of: pattern, options: .regularExpression) != nil ? page : front
    }

    static let memberPage = #"^members/[1-9][0-9]{0,9}/$"#

    static func pageURL(_ page: String, root: URL) throws -> URL {
        let page = page.range(of: memberPage, options: .regularExpression) != nil ? page : safePage(page)
        guard isTrusted(root), let url = URL(string: page, relativeTo: root)?.absoluteURL else { throw APIClientError.invalidURL }
        return url
    }

    public static func isPromotion(_ page: String) -> Bool { page.contains("oneCikar=") }

    public static func step(to url: URL, from current: URL?, root: URL, promotion: Bool = false) -> ReaderShopStep {
        let scheme = url.scheme?.lowercased() ?? ""
        if ["about", "blob"].contains(scheme) { return .stay }
        guard scheme == "https" else { return ["tel", "mailto"].contains(scheme) ? .outside(url) : .refuse }
        let host = url.host?.lowercased() ?? ""
        let home = root.host?.lowercased() ?? ""
        let ours: Set<String> = [home, "www." + home]
        if ours.contains(host) {
            let path = url.path.split(separator: "/").joined(separator: "/").lowercased()
            if path == "magaza" || path.hasPrefix("magaza/") || path == "mobil-magaza" { return .stay }
            if promotion, path == "book-requests" { return (url.query ?? "").contains("oneCikar=") ? .stay : .close }
            if path.isEmpty || path == "index.php" { return .native(.home) }
            if path.hasPrefix("login") { return .native(.login) }
            if path.hasPrefix("register") { return .native(.register) }
            return DeepLinkParser().parse(url.absoluteString).map(ReaderShopStep.native) ?? .stay
        }
        let payment = ["iyzipay.com", "iyzico.com"].contains { host == $0 || host.hasSuffix("." + $0) }
        let away = current?.host.map { !ours.contains($0.lowercased()) } ?? false
        // The bank's 3-D Secure page is reached from the payment provider, never from our own pages.
        return payment || away ? .stay : .outside(url)
    }

    /// Steps to the previous shop page. A finished payment page is skipped, so it is never opened again.
    public static func backSteps(_ earlier: [URL], root: URL) -> Int {
        let shop = root.absoluteString + front
        guard let index = earlier.lastIndex(where: { $0.absoluteString.hasPrefix(shop) && !$0.absoluteString.contains("jetonDonus=") })
        else { return 0 }
        return index - earlier.count
    }

    /// The wallet and earning pages have a blue header, the rest of the shop a violet one.
    public static func hasBlueHeader(_ url: URL) -> Bool {
        let path = url.path.lowercased()
        return path.contains("/magaza/cuzdan") || path.contains("/magaza/kazan")
    }
}

/// When a minute counts: the reader touched the screen lately, or an audiobook is playing.
public enum ReaderActivityPolicy {
    public static func counts(now: Date, touched: Date, reading: Bool, playing: Bool) -> Bool {
        playing || now.timeIntervalSince(touched) <= (reading ? 300 : 180)
    }

    /// Rewards change day at midnight in Istanbul.
    public static func day(_ date: Date = Date()) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "Europe/Istanbul")
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
