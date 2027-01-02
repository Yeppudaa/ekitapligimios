import Foundation
import Observation
import WebKit
import EkitapligimCore

/// What readers wear, the member's wallet and today's rewards. One copy serves the whole app.
@MainActor
@Observable
final class ReaderShopModel {
    private(set) var looks: [String: [ReaderLook]] = [:]
    /// Frame number to a picture below the site root.
    private(set) var frames: [Int: String] = [:]
    private(set) var summary: ShopSummary?
    private(set) var news: [RewardNews] = []
    /// Grows after every purchase or style change, so visible avatars ask again.
    private(set) var version = 0
    private(set) var closedDay = ""

    @ObservationIgnored let root: URL
    @ObservationIgnored private let service: ReaderShopRepository
    @ObservationIgnored private let defaults: UserDefaults
    private var account: String?
    @ObservationIgnored private var started = false
    @ObservationIgnored private var checked: [String: Date] = [:]
    @ObservationIgnored private var waiting: [String] = []
    @ObservationIgnored private var batch: Task<Void, Never>?
    @ObservationIgnored private var asked = 0
    @ObservationIgnored private var answered = 0
    @ObservationIgnored private var sent = Date.distantPast
    @ObservationIgnored private var last = -1
    @ObservationIgnored private var summaryDay = ""
    @ObservationIgnored private var openedAt: Date?
    /// The web session belongs to one member. It lives in memory only and is dropped on sign-out.
    @ObservationIgnored private(set) var webData = WKWebsiteDataStore.nonPersistent()
    @ObservationIgnored var touched = Date()
    /// More than one reader can be open while screens change.
    @ObservationIgnored var openReaders = 0
    @ObservationIgnored var isListening: () -> Bool = { false }

    init(root: URL, service: ReaderShopRepository, defaults: UserDefaults = .standard) {
        self.root = root
        self.service = service
        self.defaults = defaults
    }

    // MARK: Account

    func activate(account: String?) {
        guard !started || account != self.account else { return }
        started = true
        self.account = account
        summary = summary?.signedOut
        news = []
        last = -1
        sent = .distantPast
        openedAt = nil
        webData = .nonPersistent()
        invalidate()
    }

    var isMember: Bool { account != nil }

    /// The signed-in member's own summary, never the one of an earlier account.
    var wallet: ShopSummary? { summary.flatMap { isMember && $0.owner != "0" ? $0 : nil } }

    // MARK: Looks

    func looks(of userID: String?) -> [ReaderLook] { userID.flatMap { looks[$0] } ?? [] }

    func framePath(_ looks: [ReaderLook]) -> String? { looks.frame.flatMap { frames[$0.id] } }

    /// Avatars ask as they appear; requests made together travel as one.
    func want(_ userID: String?) {
        guard let id = userID, (Int(id) ?? 0) > 0 else { return }
        if let time = checked[id], (0..<30).contains(Date().timeIntervalSince(time)) { return }
        checked[id] = Date()
        waiting.append(id)
        guard batch == nil else { return }
        batch = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(90))
            await self?.loadWaiting()
        }
    }

    private func loadWaiting() async {
        while !waiting.isEmpty {
            let ids = Array(waiting.prefix(80))
            waiting.removeFirst(ids.count)
            do {
                let found = try await service.looks(userIDs: ids)
                var next = looks
                for id in ids {
                    // The owner also sees a collection that is not published yet.
                    next[id] = id == summary?.owner ? summary?.looks ?? found[id] ?? [] : found[id] ?? []
                }
                if next != looks { looks = next }
            } catch {
                ids.forEach { checked[$0] = nil }
            }
        }
        batch = nil
    }

    /// After a purchase or a changed style, every avatar is asked again.
    func invalidate() {
        checked = [:]
        version += 1
    }

    // MARK: Wallet

    @discardableResult
    func refresh() async -> Bool {
        let account = account
        guard let (next, owner) = try? await service.summary(), account == self.account, owner == account else { return false }
        var fresh = next
        // The "taken" message stays readable while the numbers behind it are renewed.
        if let old = summary, old.owner == next.owner, old.daily?.justTaken == true, next.daily?.claimed == true {
            fresh.daily = old.daily
        }
        if fresh != summary { summary = fresh }
        if !next.frames.isEmpty, next.frames != frames { frames = next.frames }
        if let own = next.looks, looks[next.owner] != own { looks[next.owner] = own }
        closedDay = defaults.string(forKey: closedKey) ?? ""
        summaryDay = ReaderActivityPolicy.day()
        return true
    }

    /// Called when a shop page closes: something may have been bought or changed there.
    func shopClosed() {
        invalidate()
        nudge()
        Task { await refresh() }
    }

    private func apply(coins: Int?, giftCoins: Int?) {
        guard var next = wallet else { return }
        if let coins { next.coins = max(0, coins) }
        if let giftCoins { next.giftCoins = max(0, giftCoins) }
        if next != summary { summary = next }
    }

    // MARK: Votes

    func vote(bookID: Int) async throws -> BookVote { try await service.vote(bookID: bookID) }

    // MARK: Rewards

    /// A rating, comment or shelf change may have earned something; the next signal is sent right away.
    func nudge() { asked += 1 }

    /// Runs while the app is on screen. The server measures the real time and decides about rewards.
    func keepSignalling() async {
        while !Task.isCancelled {
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            guard let account else { continue }
            let now = Date()
            if !summaryDay.isEmpty, summaryDay != ReaderActivityPolicy.day(now) { await refresh() }
            let active = ReaderActivityPolicy.counts(now: now, touched: touched, reading: openReaders > 0, playing: isListening())
            if asked == answered, !active || (0..<60).contains(now.timeIntervalSince(sent)) { continue }
            answered = asked
            sent = now
            guard let reply = try? await service.signal(since: last), account == self.account else { continue }
            last = reply.last
            news += reply.news
            apply(coins: reply.coins, giftCoins: reply.giftCoins)
        }
    }

    func dismissNews() { if !news.isEmpty { news.removeFirst() } }

    var showsDaily: Bool {
        guard let daily = wallet?.daily else { return false }
        return daily.isOnOffer && closedDay != ReaderActivityPolicy.day()
    }

    func takeDaily() async -> Bool {
        let account = account
        guard let reply = try? await service.takeDaily(), account == self.account else { return false }
        apply(coins: reply.coins, giftCoins: reply.giftCoins)
        if var next = wallet {
            next.daily = reply.daily
            summary = next
        }
        return true
    }

    func closeDaily() {
        closedDay = ReaderActivityPolicy.day()
        defaults.set(closedDay, forKey: closedKey)
    }

    private var closedKey: String { "shop.daily.closed." + (summary?.owner ?? "0") }

    // MARK: Web pages

    enum WebError: Error { case notReady }

    /// Opens a page as the signed-in member; an open session is used again for twenty minutes.
    func webRequest(page: String, again: Bool = false) async throws -> URLRequest {
        #if DEBUG
        // Web pages cannot be intercepted, so offline UI tests see an empty one and never reach the site.
        if ProcessInfo.processInfo.arguments.contains("-modern-parity-ui-fixture"), let blank = URL(string: "about:blank") {
            return URLRequest(url: blank)
        }
        #endif
        guard let account else { return try await service.pageRequest(page: page, renew: false).request }
        if !again, let openedAt, (0..<1_200).contains(Date().timeIntervalSince(openedAt)) {
            return try await service.pageRequest(page: page, renew: false).request
        }
        // Renews an expired token before it is used.
        guard await refresh(), account == self.account else { throw WebError.notReady }
        let reply = try await service.pageRequest(page: page, renew: true)
        guard account == self.account else { throw WebError.notReady }
        if reply.usesBridge { openedAt = Date() }
        return reply.request
    }

    func expireWebSession() { openedAt = nil }

    func siteURL(_ path: String) -> URL? { URL(string: path, relativeTo: root)?.absoluteURL }

    func mediaURL(userID: String, look: ReaderLook) -> URL? {
        var parts = URLComponents(url: root.appendingPathComponent("magaza/looks.php"), resolvingAgainstBaseURL: false)
        parts?.queryItems = [URLQueryItem(name: "ids", value: userID), URLQueryItem(name: "media", value: look.image)]
        return parts?.url
    }
}
