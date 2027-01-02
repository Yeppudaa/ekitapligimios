#if DEBUG
import SwiftUI
import Foundation
import EkitapligimCore

/// Offline harness for the shipping SwiftUI screens. All transports are intercepted, including
/// unexpected requests; mutations receive 405 except explicit local audio and library fixtures.
/// No bootstrap runs and no request or mutation can leave the simulator.
@MainActor
struct ModernParityUITestHost: View {
    @StateObject private var fixtureContainer: AppContainer
    @State private var audioController: AudioPlaybackController?
    private let audioRepository: AudioRepository?
    private let fixtureSession: ModernParityTokenStore
    private let screen: String
    private let guest: Bool
    private let largeText: Bool
    private let dark: Bool
    private let shellNavigation: Bool
    private let socialNavigation: Bool
    @State private var prepared = false
    @State private var audioID: Int?
    @State private var audioLibrary = false
    @State private var audioPlayer = false

    init() {
        let environment = ProcessInfo.processInfo.environment
        screen = environment["MODERN_PARITY_SCREEN"] ?? "home"
        guest = environment["MODERN_PARITY_GUEST"] == "1"
        largeText = environment["MODERN_PARITY_LARGE_TEXT"] == "1"
        dark = environment["MODERN_PARITY_DARK"] == "1"
        shellNavigation = environment["MODERN_PARITY_SHELL_NAVIGATION"] == "1"
        socialNavigation = environment["MODERN_PARITY_SOCIAL_NAVIGATION"] == "1"
        ModernParityLibraryFixture.seed(book: ModernParityPayload.book(2), library: ModernParityPayload.library)
        // A card closed in an earlier test must not stay closed here.
        UserDefaults.standard.removeObject(forKey: "shop.daily.closed.900001")
        URLProtocol.registerClass(ModernParityProtocol.self)
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [ModernParityProtocol.self]
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.httpAdditionalHeaders = [ModernParityAudioFixture.markerHeader: ModernParityAudioFixture.markerValue]
        let session = URLSession(configuration: configuration)
        let tokens = ModernParityTokenStore(guest: guest)
        fixtureSession = tokens
        let container = AppContainer(apiSession: session, tokenStore: tokens)
        _fixtureContainer = StateObject(wrappedValue: container)
        // Keep production origin validation intact: the injected protocol captures all traffic locally.
        // Root navigation and standalone audio screenshots observe the very same playback instance.
        audioRepository = container.audioRepository
        _audioController = State(initialValue: container.audioPlayback)
    }

    var body: some View {
        Group {
            if prepared {
                content
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("modern-parity-ready")
            } else {
                ProgressView().accessibilityIdentifier("modern-parity-preparing")
            }
        }
        .environmentObject(fixtureContainer)
        .dynamicTypeSize(largeText ? .accessibility3 : .large)
        .preferredColorScheme(dark ? .dark : .light)
        .task {
            guard !prepared else { return }
            if let session = try? await fixtureSession.loadSession() {
                fixtureContainer.authState = .signedIn(session)
                // Cancel observer tasks synchronously, before yielding the main actor. The harness
                // does not enumerate entitlements, prepare products, restore, purchase or register push.
                fixtureContainer.storeKit.stopObservingTransactions()
                await fixtureContainer.refreshSessionData()
            }
            if screen == "vip-review" || screen == "vip-card-review" {
                fixtureContainer.storeKit.seedVipReviewOffer(displayPrice: "₺6.499,99")
            }
            if screen == "catalog" { fixtureContainer.selectedTab = .catalog }
            if screen == "profile" { fixtureContainer.selectedTab = .profile }
            if socialNavigation && screen == "live" { fixtureContainer.open(route: .liveActivity) }
            if screen == "keyboard-shell" {
                switch ProcessInfo.processInfo.environment["MODERN_PARITY_KEYBOARD_DESTINATION"] {
                case "forum": fixtureContainer.open(route: .forum)
                case "agenda": fixtureContainer.open(route: .bookAgenda)
                case "conversation": fixtureContainer.open(route: .conversation(980001))
                case "chat": fixtureContainer.open(route: .chatRoom(4))
                case "book-detail": fixtureContainer.open(route: .bookDetail(900042))
                default: break
                }
            }
            if shellNavigation {
                switch screen {
                case "requests": fixtureContainer.open(route: .requests)
                case "agenda": fixtureContainer.open(route: .bookAgenda)
                case "live": fixtureContainer.open(route: .liveActivity)
                case "forum": fixtureContainer.open(route: .forum)
                default: break
                }
            }
            if ModernParityAudioFixture.enabled, let audioController {
                audioController.activate(account: ModernParityTokenStore.username)
                audioController.setVolume(0)
                audioController.start(bookID: 101)
            }
            prepared = true
        }
        .onDisappear { audioController?.close(); fixtureContainer.storeKit.stopObservingTransactions() }
    }

    @ViewBuilder private var content: some View {
        if socialNavigation && screen == "live" {
            RootView().environment(\.scenePhase, .active)
        } else if shellNavigation && ["requests", "agenda", "live", "forum"].contains(screen) {
            RootView().environment(\.scenePhase, ModernParityLibraryFixture.enabled ? .active : .inactive)
        } else {
            standaloneContent
        }
    }

    @ViewBuilder private var standaloneContent: some View {
        switch screen {
        case "home", "menu", "catalog", "profile", "keyboard-shell":
            let winterPreview = ProcessInfo.processInfo.environment["MODERN_PARITY_WINTER"] == "1"
            RootView().environment(\.scenePhase, ModernParityLibraryFixture.enabled || winterPreview ? .active : .inactive)
        case "library": NavigationStack { LibraryView() }
        case "requests": NavigationStack { BookRequestsView() }
        case "forum": CommunityView()
        case "threads": NavigationStack { ForumThreadsView(forum: ForumDTO(id: "1", title: "Kitap Kulübü", description: "Okuduğumuz kitapları birlikte keşfedelim.")) }
        case "authors": NavigationStack { DirectoryView(kind: .author) }
        case "publishers": NavigationStack { DirectoryView(kind: .publisher) }
        case "profile-edit": NavigationStack { ProfileEditView() }
        case "agenda": NavigationStack { BookAgendaView() }
        case "agenda-detail": NavigationStack { BookAgendaDetailView(postID: "940001") }
        case "live": NavigationStack { LiveActivityView() }
        case "notifications": NavigationStack { NotificationsView() }
        case "members": NavigationStack { MembersView() }
        case "member-profile": NavigationStack { MemberProfileView(memberID: "900002") }
        case "messages": NavigationStack { ConversationsView() }
        case "login": LoginView()
        case "register": LoginView(initialMode: .register)
        case "chat": NavigationStack { ChatView(initialRoomID: "4") }
        case "vip-review", "vip-card-review", "membership-review": NavigationStack { PremiumView() }
        case "audio", "audio-detail", "audio-library", "audio-player": audioContent
        default: Text("Unknown fixture screen").accessibilityIdentifier("modern-parity-error")
        }
    }

    @ViewBuilder private var audioContent: some View {
        if let audioRepository, let audioController {
            NavigationStack {
                Group {
                    if screen == "audio-player" {
                        AudioPlayerView(controller: audioController, onBook: { audioID = $0 }, onPremium: {}, onLogin: {})
                    }
                    else if screen == "audio-detail" { audioDetail(101, repository: audioRepository, controller: audioController) }
                    else if screen == "audio-library" { audioLibraryView(repository: audioRepository, controller: audioController) }
                    else {
                        AudioBooksView(repository: audioRepository, controller: audioController,
                            account: guest ? nil : ModernParityTokenStore.username,
                            onBook: { audioID = $0 }, onLibrary: { audioLibrary = true },
                            onLogin: {}, onPremium: {}, onPlayer: { audioPlayer = true })
                    }
                }
                .navigationDestination(item: $audioID) { id in audioDetail(id, repository: audioRepository, controller: audioController) }
                .navigationDestination(isPresented: $audioLibrary) { audioLibraryView(repository: audioRepository, controller: audioController) }
                .navigationDestination(isPresented: $audioPlayer) { AudioPlayerView(controller: audioController, onBook: { audioID = $0 }, onPremium: {}, onLogin: {}) }
            }
        } else { Text("Fixture configuration error").accessibilityIdentifier("modern-parity-error") }
    }

    private func audioDetail(_ id: Int, repository: AudioRepository, controller: AudioPlaybackController) -> some View {
        AudioBookDetailView(bookID: id, repository: repository, controller: controller,
            account: guest ? nil : ModernParityTokenStore.username, onBook: { audioID = $0 },
            onLogin: {}, onPremium: {}, onPlayer: { audioPlayer = true }, onLibrary: { audioLibrary = true })
    }
    private func audioLibraryView(repository: AudioRepository, controller: AudioPlaybackController) -> some View {
        AudioLibraryView(repository: repository, controller: controller,
            account: guest ? nil : ModernParityTokenStore.username,
            onBook: { audioID = $0 }, onBrowse: { audioLibrary = false }, onLogin: {})
    }
}

private actor ModernParityTokenStore: TokenStore {
    static let username = "parity-fixture"
    private let guest: Bool
    init(guest: Bool) { self.guest = guest }
    func accessToken() async throws -> String? { guest ? nil : "ms_at_offline_fixture_never_send_to_network" }
    func loadSession() async throws -> Session? {
        guest ? nil : Session(accessToken: "ms_at_offline_fixture_never_send_to_network", refreshToken: nil, username: Self.username, userID: "900001")
    }
    func save(session: Session) async throws {}
    func clear() async throws {}
    func replaceSession(_ session: Session?, ifMatching expected: Session) async throws -> Bool { false }
}

private final class ModernParityProtocol: URLProtocol, @unchecked Sendable {
    private var homeCoverWork: DispatchWorkItem?
    private static let catalogFailureLock = NSLock()
    private static var didFailFilteredCatalog = false
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func startLoading() {
        guard let url = request.url else { client?.urlProtocol(self, didFailWithError: URLError(.badURL)); return }
        if let shop = ModernParityShopFixture.response(for: request) {
            deliver(url: url, status: 200, headers: ["Content-Type": shop.mime, "Cache-Control": "no-store"], data: shop.data)
            return
        }
        if url.host == "portrait.invalid", url.path == "/reader.png" {
            deliver(url: url, status: 200, headers: ["Content-Type": "image/png"],
                    data: ModernParityAgendaMediaFixture.photo)
            return
        }
        if ProcessInfo.processInfo.environment["MODERN_PARITY_SCREEN"] == "profile",
           request.httpMethod == "POST", url.path == "/iyzico/mobil-abonelik" || url.path == "/mobil-hesap/index.php" {
            let options = #"{"optional":["newsletter","connected","signature","applications","books","audio","bookmarks"]}"#
            let privacy = #"{"owner":"900001","section":"privacy","page":1,"more":false,"values":{"visible":"1","activity_visible":"1","allow_view_profile":"members"},"items":[]}"#
            let payload = url.path == "/mobil-hesap/index.php" ? privacy : options
            deliver(url: url, status: 200, headers: ["Content-Type": "application/json"], data: Data(payload.utf8))
            return
        }
        if ProcessInfo.processInfo.environment["MODERN_PARITY_SCREEN"] == "membership-review",
           url.path == "/iyzico/mobil" || url.path == "/iyzico/mobil-abonelik" {
            let payload: String
            if url.path == "/iyzico/mobil" {
                payload = #"{"plans":[{"id":1,"code":"aylik","title":"1 Aylık Premium","amount_minor":10000,"length_unit":"month","length_amount":1,"can_purchase":true},{"id":2,"code":"ucaylik","title":"3 Aylık Premium","amount_minor":24000,"length_unit":"month","length_amount":3,"can_purchase":true},{"id":3,"code":"altiaylik","title":"6 Aylık Premium","amount_minor":40000,"length_unit":"month","length_amount":6,"can_purchase":true},{"id":4,"code":"yillik","title":"1 Yıllık Premium","amount_minor":75000,"length_unit":"year","length_amount":1,"can_purchase":true},{"id":5,"code":"vip","title":"Sınırsız Premium","amount_minor":250000,"length_unit":"","length_amount":0,"can_purchase":true}],"order":null,"checkout_ready":true}"#
            } else {
                payload = #"{"current":null,"targets":[],"blocked":false,"membership":{"active":true,"title":"1 Aylık Premium","remaining":"21 gün"},"items":[{"id":23,"status":"ACTIVE","title":"1 Aylık Premium","label":"Yenileme açık","created":1797656400,"until":1800334800,"next":1800334800,"scheduled":0,"archive":false,"refresh":true,"card":true,"stop":true,"price":"100,00 ₺"}],"history":{"types":{"tumu":"Tümü"},"channels":{"tumu":"Tüm kaynaklar"},"filter":"tumu","channel":"tumu","page":1,"pages":1,"count":0,"rows":[],"active":[],"upcoming":[]}}"#
            }
            deliver(url: url, status: 200, headers: ["Content-Type": "application/json"], data: Data(payload.utf8))
            return
        }
        if url.path == "/iyzico/mobil", ProcessInfo.processInfo.environment["MODERN_PARITY_SCREEN"] == "vip-card-review",
           request.httpMethod == "GET" {
            let payload = #"{"plans":[{"id":6,"code":"vip_destekci","title":"VIP Destekçi Üyeliği","amount_minor":500000,"length_unit":"","length_amount":0,"can_purchase":true,"active":false,"ends_at":0}],"order":null,"checkout_ready":true}"#
            deliver(url: url, status: 200, headers: ["Content-Type": "application/json"], data: Data(payload.utf8))
            return
        }
        if ProcessInfo.processInfo.environment["READING_ROOM_RICH_MESSAGES"] == "1",
           url.path.hasSuffix("/conversation-detail/980001"),
           URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.contains(.init(name: "image_id", value: "21")) == true {
            let authorized = request.value(forHTTPHeaderField: "Authorization") == "Bearer ms_at_offline_fixture_never_send_to_network"
            deliver(url: url, status: authorized ? 200 : 403,
                    headers: ["Content-Type": authorized ? "image/png" : "application/json", "Cache-Control": "no-store"],
                    data: authorized ? ModernParityAgendaMediaFixture.photo : Data())
            return
        }
        if let media = ModernParityAgendaMediaFixture.response(for: request) {
            deliver(url: url, status: media.status, headers: ["Content-Type": media.mime, "Cache-Control": "no-store"], data: media.data)
            return
        }
        if url.path.hasPrefix("/_offline_search_cover/"),
           let file = Bundle.main.url(forResource: url.deletingPathExtension().lastPathComponent, withExtension: "jpg"),
           let data = try? Data(contentsOf: file) {
            deliver(url: url, status: 200, headers: ["Content-Type": "image/jpeg"], data: data)
            return
        }
        if let cover = ModernParityHomeCoverFixture.response(for: url) {
            let work = DispatchWorkItem { [weak self] in
                self?.deliver(url: url, status: cover.status,
                              headers: ["Content-Type": "image/png", "Cache-Control": "no-store"], data: cover.data)
            }
            homeCoverWork = work
            DispatchQueue.main.asyncAfter(deadline: .now() + cover.delay, execute: work)
            return
        }
        // URLProtocol may receive a request before URLSession applies additional headers.
        // Mark the already intercepted DEBUG transport itself; origin and token guards
        // remain enforced by the local fixture, and no request reaches the network.
        var libraryRequest = request
        libraryRequest.setValue(ModernParityAudioFixture.markerValue,
                                forHTTPHeaderField: ModernParityAudioFixture.markerHeader)
        if let result = ModernParityLibraryFixture.response(for: libraryRequest) {
            deliver(url: url, status: result.status, headers: result.headers, data: result.data)
            return
        }
        if let result = ModernParityAudioFixture.response(for: request) {
            deliver(url: url, status: result.status, headers: result.headers, data: result.data)
            return
        }
        let readOnly = request.httpMethod == nil || request.httpMethod == "GET" || request.httpMethod == "HEAD"
        if readOnly, url.path.hasSuffix("/ios-api/v1/forums") {
            let categoryForums = ProcessInfo.processInfo.environment["MODERN_PARITY_CATEGORY_FORUMS"] ?? "normal"
            let response: (status: Int, payload: [String: Any])?
            switch categoryForums {
            case "empty": response = (200, ["forums": []])
            case "failure": response = (503, ["errors": ["Deliberate offline category forum failure"]])
            case "unrelated": response = (200, ["forums": [["id": "900", "title": "Genel Sohbet", "is_book_forum": false]]])
            default: response = nil
            }
            if let response {
                guard let data = try? JSONSerialization.data(withJSONObject: response.payload) else {
                    client?.urlProtocol(self, didFailWithError: URLError(.cannotDecodeContentData)); return
                }
                deliver(url: url, status: response.status,
                        headers: ["Content-Type": "application/json", "Cache-Control": "no-store"], data: data)
                return
            }
        }
        if readOnly, ProcessInfo.processInfo.environment["MODERN_PARITY_CATALOG_FAILURE"] == "1", url.path.hasSuffix("/books") {
            let filtered = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.contains(where: { $0.name == "category" && !($0.value ?? "").isEmpty }) == true
            NSLog("MODERN_CATALOG_FIXTURE books-request filtered=%d failurePath=%d", filtered ? 1 : 0, url.path.hasSuffix("/ios-api/v1/books") ? 1 : 0)
        }
        if readOnly, ProcessInfo.processInfo.environment["MODERN_PARITY_CATALOG_FAILURE"] == "1",
           url.path.hasSuffix("/ios-api/v1/books"),
           URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.contains(where: { $0.name == "category" && !($0.value ?? "").isEmpty }) == true {
            Self.catalogFailureLock.lock()
            let fail = !Self.didFailFilteredCatalog
            Self.didFailFilteredCatalog = true
            Self.catalogFailureLock.unlock()
            NSLog("MODERN_CATALOG_FIXTURE response-status=%d", fail ? 503 : 200)
            let payload: [String: Any] = fail ? ["errors": ["Deliberate offline category failure"]]
                : ["books": [ModernParityPayload.book(100)], "pagination": ["page": 1, "pages": 1, "total": 1]]
            guard let data = try? JSONSerialization.data(withJSONObject: payload) else {
                client?.urlProtocol(self, didFailWithError: URLError(.cannotDecodeContentData)); return
            }
            deliver(url: url, status: fail ? 503 : 200, headers: ["Content-Type": "application/json", "Cache-Control": "no-store"], data: data)
            return
        }
        if readOnly, ["/books", "/books/"].contains(url.path),
           URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.contains(.init(name: "featured", value: "1")) == true {
            let cards = (1...4).map { value in
                "<article class='xcuBktCatalog-card'><div class='xcuBktCatalog-bookTitle'><a href='/konular/offline-book.\(900040 + value)/'>Okurların seçtiği hikâye \(value)</a></div><div class='xcuBktCatalog-author'>Örnek Yazar</div><span class='xcuBktCatalog-tag'>Roman</span></article>"
            }.joined()
            deliver(url: url, status: 200, headers: ["Content-Type": "text/html; charset=utf-8"], data: Data(cards.utf8))
            return
        }
        if readOnly, url.path.hasSuffix("/book-agenda/940001/comments"),
           ProcessInfo.processInfo.environment["MODERN_PARITY_AGENDA_COMMENTS_FAILURE"] == "1" {
            deliver(url: url, status: 503, headers: ["Content-Type": "application/json"],
                    data: Data(#"{"errors":["Offline comment failure"]}"#.utf8))
            return
        }
        if readOnly, url.path.hasSuffix("/me/audio-comments"),
           ProcessInfo.processInfo.environment["MODERN_PARITY_AUDIO_COMMENTS"] == "unavailable" {
            deliver(url: url, status: 503, headers: ["Content-Type": "application/json", "Cache-Control": "no-store"],
                    data: Data(#"{"errors":[{"code":"audio_unavailable","message":"Offline audiobook comments unavailable"}]}"#.utf8))
            return
        }
        let payload: [String: Any] = readOnly ? ModernParityPayload.response(for: url) : ["success": false, "errors": ["Offline UI fixtures reject all mutations."]]
        guard let data = try? JSONSerialization.data(withJSONObject: payload) else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotDecodeContentData)); return
        }
        deliver(url: url, status: readOnly ? 200 : 405, headers: ["Content-Type": "application/json", "Cache-Control": "no-store"], data: data)
    }
    private func deliver(url: URL, status: Int, headers: [String: String], data: Data) {
        guard let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: headers) else {
            client?.urlProtocol(self, didFailWithError: URLError(.cannotDecodeContentData)); return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        var offset = 0
        while offset < data.count {
            let end = min(data.count, offset + 65_536)
            client?.urlProtocol(self, didLoad: data.subdata(in: offset..<end)); offset = end
        }
        client?.urlProtocolDidFinishLoading(self)
    }
    override func stopLoading() { homeCoverWork?.cancel() }
}

/// Synthetic books and accounts are purposefully distinct from production IDs and credentials.
private enum ModernParityPayload {
    static let timestamp = 1_792_230_000
    static let actor: [String: Any] = ["id": "900002", "username": "Ada", "avatar_url": "", "is_premium": false]
    static let profile: [String: Any] = ["id": "900001", "username": "parity-fixture", "email": "fixture@example.invalid", "about": "Kitaplarla yeni dünyalar keşfediyorum.", "message_count": 26, "reaction_score": 48, "trophy_points": 10, "is_online": true, "can_edit": true, "role": ["is_premium": true, "role_type": "premium", "role_label": "Premium Üye"], "avatar_url": "", "banner_url": ""]
    static let room: [String: Any] = ["id": 4, "name": "Okur Sohbeti", "description": "Kitaplar, yazarlar ve yeni keşifler üzerine sohbet edin.", "can_send": true, "user_count": 28, "is_read_only": false]
    static let forums: [[String: Any]] = [
        ["id": "1", "title": "Kitap Kulübü", "description": "Aynı hikâyede buluşalım. Okuduklarını paylaş, yeni kitaplar keşfet.", "thread_count": 18, "stats": "18 konu · 124 mesaj", "is_book_forum": true],
        ["id": "2", "title": "Okuma Köşesi", "description": "Yeni öneriler ve okuma yolculukları.", "thread_count": 12],
        ["id": "3", "title": "Edebiyat Üzerine", "description": "Yazarların ve kelimelerin dünyasına birlikte bakalım.", "thread_count": 34],
        ["id": "6", "title": "Roman", "description": "Yeni hikâyeler keşfet.", "thread_count": 120, "is_book_forum": true],
        ["id": "7", "title": "Edebiyat", "description": "Kelimelerin dünyası.", "thread_count": 84, "is_book_forum": true],
        ["id": "9", "title": "Bilim", "description": "Merakının peşinden git.", "thread_count": 32, "is_book_forum": true]
    ]
    static let library: [[String: Any]] = [
        ["book_id": "900042", "title": "Kutup Yıldızı - Yaz Rüzgârı", "author": "Örnek Yazar", "shelf_state": "reading", "progress_percent": 42, "last_read_page": 84, "page_count": 200, "cover_url": "", "is_favorite": true],
        ["book_id": "900043", "title": "Yeni Bir Hikâye", "author": "Örnek Yazar", "shelf_state": "want_to_read", "progress_percent": 0, "last_read_page": 0, "page_count": 240, "cover_url": ""]
    ]
    static let requests: [[String: Any]] = (1...6).map(requestItem)

    private static func requestItem(_ value: Int) -> [String: Any] {
        let title = value == 1 ? "Bir Sonraki Hikâyemiz" : "Okurların Seçtiği Kitap \(value)"
        let status = value == 3 ? "ACQUIRED" : value == 4 ? "REJECTED" : "PENDING"
        var item: [String: Any] = [:]
        item["id"] = String(910000 + value)
        item["title"] = title
        item["author"] = "Örnek Yazar"
        item["requested_by"] = "Ada"
        item["user_id"] = 900002
        item["vote_count"] = 8 + value
        item["status"] = status
        item["book_id"] = value == 3 ? "900042" : ""
        return item
    }
    static func book(_ value: Int) -> [String: Any] {
        var item: [String: Any] = ["id": String(900040 + value), "title": ["Varoluş Yolunda Sayılı Yıllar", "Sonsuzluğun Büyüsü", "Beyaz Zambaklar Ülkesinde", "Küçük Prens"][value % 4], "author": value == 3 ? "Grigori Petrov" : "Örnek Yazar", "publisher": "Örnek Yayınevi", "isbn": "", "category": "Roman", "language": "Türkçe", "publish_year": "2024", "description": "Her sayfada yeni bir dünya. Okuma yolculuğunda sana eşlik edecek bir hikâye.", "cover_url": "", "pdf_url": "", "page_count": 200, "is_premium_only": false, "view_count": 320, "download_count": 18, "rating": 4.5, "file_type": "PDF"]
        if let cover = ModernParityHomeCoverFixture.url(for: value) { item["cover_url"] = cover }
        if value == 2, ProcessInfo.processInfo.environment["MODERN_PARITY_CARD_SIZING"] == "1" {
            item["title"] = "Birlikte Keşfettiğimiz Hikâyelerin İzinde Uzun Bir Okuma Yolculuğunun Unutulmaz Sayfaları"
            item["author"] = ""
            item["category"] = ""
            item["page_count"] = 0
            item.removeValue(forKey: "rating")
        }
        return item
    }
    static func audioBook(_ value: Int) -> [String: Any] {
        if ModernParityAudioFixture.enabled { return ModernParityAudioFixture.book(value) }
        return ["thread_id": value, "title": value == 101 ? "Beyaz Zambaklar Ülkesinde" : "Küçük Prens", "author": value == 101 ? "Grigori Petrov" : "Antoine de Saint-Exupéry", "narrator": "Örnek Seslendiren", "description": "Bir hikâyeye kulak ver. Okuma dünyasına yeni bir ses katan bu eserde her bölüm yeni bir yolculuk.", "cover_url": "", "duration": 5715, "duration_label": "1 sa 35 dk", "language": "Türkçe", "publisher": "Örnek Yayınevi", "can_listen": false, "chapter_count": 1, "categories": [["id": 1, "title": "Roman"]], "chapters": [["chapter_id": value * 10, "title": "Birinci Bölüm", "duration": 5715]], "user_state": ["saved": true, "progress": 42, "position": 2400, "chapter_id": value * 10]]
    }
    static func response(for url: URL) -> [String: Any] {
        let path = url.path
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        let search = query.first { $0.name == "q" }?.value ?? ""
        if path == "/mobil-arama" || path == "/mobil-arama/" {
            var editions: [[String: Any]] = []
            if search.lowercased().hasPrefix("gizli anlarin") {
                for (index, id) in ["2208", "59719"].enumerated() {
                    var edition = book(index + 1)
                    edition["id"] = id
                    if Bundle.main.url(forResource: "review-cover-\(id)", withExtension: "jpg") != nil {
                        edition["cover_url"] = "https://ekitapligim.com/_offline_search_cover/review-cover-\(id).jpg"
                    }
                    edition["title"] = "Gizli Anların Yolcusu"
                    edition["author"] = "Ayşe Kulin"
                    edition["publisher"] = "Everest Yayınları"
                    editions.append(edition)
                }
            }
            var response: [String: Any] = [
                "version": 1, "books": editions, "authors": [], "publishers": [],
                "pagination": ["page": 1, "per_page": 30, "pages": 1, "total": editions.count]
            ]
            if search.hasSuffix("yolcsu") || search.hasSuffix("yolcusuu") {
                response["corrected"] = "gizli anlarin yolcusu"
            }
            if search.lowercased() == "yarros rebecca" {
                response["authors"] = [["name": "Rebecca Yarros", "count": 16,
                                        "url": "/mobil-arama/book-authors/rebecca-yarros/"]]
            }
            if search.lowercased() == "is bankasi" {
                response["publishers"] = [["name": "Türkiye İş Bankası Kültür Yayınları", "count": 829,
                                           "url": "/mobil-arama/book-publishers/turkiye-is-bankasi-kultur-yayinlari/"]]
            }
            return response
        }
        if path.hasSuffix("/legal/terms") {
            return ["version": "offline-fixture", "eula_url": "https://ekitapligim.com/eula",
                    "terms_url": "https://ekitapligim.com/yardim/kurallar/", "privacy_url": "https://ekitapligim.com/yardim/gizlilik-politikasi/",
                    "support_url": "https://ekitapligim.com/diger/iletisim", "moderation_sla_hours": 24]
        }
        if path.hasSuffix("/me/audio-comments") {
            let empty = ProcessInfo.processInfo.environment["MODERN_PARITY_AUDIO_COMMENTS"] == "empty"
            let comments: [[String: Any]] = empty ? [] : [
                ["id": "980001", "post_id": 980001, "thread_id": 101,
                 "thread_title": "Beyaz Zambaklar Ülkesinde", "user_id": 900001, "username": "parity-fixture",
                 "message": "Seslendirme çok akıcı. Hikâyenin duygusunu koruyan anlatımı sayesinde dinlerken her bölümde yeni ayrıntılar keşfettim.",
                 "post_date": timestamp, "can_edit": true, "can_delete": false, "can_reply": true],
                ["id": "980002", "post_id": 980002, "thread_id": 102,
                 "thread_title": "Küçük Prens", "user_id": 900001, "username": "parity-fixture",
                 "message": "Küçük Prens'i yeniden dinlemek çok güzeldi. Seslendirenin sakin anlatımı ve bölüm geçişleri hikâyeye odaklanmamı kolaylaştırdı.",
                 "post_date": timestamp - 300, "can_edit": false, "can_delete": false, "can_reply": true]
            ]
            return ["scope": "audio", "comments": comments, "items": comments,
                    "pagination": ["page": 1, "per_page": 30, "pages": 1, "total": comments.count]]
        }
        if path.hasSuffix("/audio-library") {
            return ["api_version": 1, "books": [audioBook(101), audioBook(102)], "counts": ["saved": 2, "listening": 1, "completed": 0, "favorite": 1, "later": 1, "history": 2], "resume_book": audioBook(101), "stats": ["total": "1 sa 12 dk", "month": "42 dk", "completed": "0", "active": "1"]]
        }
        if path.hasSuffix("/audio-books") {
            let books = search.isEmpty ? [audioBook(101), audioBook(102)] : [audioBook(101)]
            return ["api_version": 1, "available": true, "books": books, "hero": audioBook(101), "categories": [["id": 1, "title": "Roman", "count": 2]], "pagination": ["page": 1, "pages": 1, "total": books.count], "sections": [["title": "Yeni eklenenler", "hint": "Dinleyeceğin yeni hikâyeler", "books": books]]]
        }
        if path.contains("/audio-books/") {
            let bookID = Int(url.lastPathComponent) ?? 101
            let relatedID = ModernParityAudioFixture.enabled && bookID == 102 ? 101 : 102
            return ["api_version": 1, "book": audioBook(bookID), "related": [audioBook(relatedID)], "same_author": []]
        }
        if path.hasSuffix("/book-stats") { return ["total_books": 35818, "total_authors": 13656, "total_publishers": 2000, "total_categories": 32] }
        if path.hasSuffix("/me/subscription") {
            let premium = ProcessInfo.processInfo.environment["MODERN_PARITY_STANDARD_MEMBER"] != "1"
            return ["is_premium": premium, "plan_name": premium ? "Premium" : "", "user_tier": premium ? "premium" : "member", "remaining_days": premium ? 24 : 0, "expiration_time": premium ? timestamp + 86400 * 24 : 0]
        }
        if path.hasSuffix("/me/library") { return ["items": library] }
        if path.hasSuffix("/me/reading-stats") { return ["daily_goal_minutes": 45, "total_pages": 324, "total_seconds": 7200, "today_pages": 22, "today_seconds": 960, "goal_progress_percent": 35, "streak_count": 6] }
        if path.hasSuffix("/me/notifications/counts") { return ["unread": 0, "conversations_unread": 0] }
        if path.hasSuffix("/me/notifications") {
            return ["items": [
                ["id": "970001", "type": "user", "action": "profile_visit", "title": "Profil ziyareti", "message": "Ada profilini ziyaret etti.", "actor_username": "Ada", "actor_user_id": 900002, "content_id": 900002, "app_route": "member/900002", "event_date": timestamp, "is_read": false],
                ["id": "970002", "type": "book", "title": "Kitap güncellemesi", "message": "Yeni Bir Hikâye hakkında toplulukta yeni bir paylaşım var.", "app_route": "book/900042", "event_date": timestamp - 300, "is_read": true]
            ], "counts": ["unread": 1, "unviewed": 1]]
        }
        if path.hasSuffix("/me/blocked-members") { return ["members": []] }
        if path.hasSuffix("/me") {
            var value = profile
            if ProcessInfo.processInfo.environment["MODERN_PARITY_STANDARD_MEMBER"] == "1" {
                value["role"] = ["is_premium": false, "role_type": "member", "role_label": "Üye"]
            }
            return value
        }
        if path.hasSuffix("/book-requests") {
            let mode = ProcessInfo.processInfo.environment["READING_ROOM_REQUEST_ACCESS"] ?? ""
            if mode == "membership" || mode == "exhausted" {
                let premium = mode == "exhausted"
                return ["items": requests, "request_quota": ["is_premium": premium,
                    "limit": premium ? 5 : 0, "used": premium ? 5 : 0, "remaining": 0,
                    "can_request": false, "resets_at": 1796072400, "timezone": "Europe/Istanbul"]]
            }
            // The first six letters are only a sample of the site-wide board.
            return ["items": requests, "stats": ["total": 624, "pending": 271, "acquired": 346,
                                                   "rejected": 7, "support": 1174]]
        }
        if path.hasSuffix("/chat/rooms") { return ["items": [room], "capabilities": ["authenticated": true, "can_use": true]] }
        if path.contains("/chat/rooms/") {
            let after = query.first { $0.name == "after_id" }?.value
            let messages: [[String: Any]] = after == nil ? (1...24).map(chatMessageItem) : []
            let pagination: [String: Any] = ["oldest_id": 920001, "newest_id": 920024, "has_more": false]
            let reactions: [[String: Any]] = [["reaction_id": 1, "title": "Beğen", "emoji": "👍"]]
            var result: [String: Any] = [:]
            result["room"] = room
            result["items"] = messages
            result["pagination"] = pagination
            result["reaction_options"] = reactions
            return result
        }
        if path.hasSuffix("/live-activity") {
            let items: [[String: Any]] = (1...8).map(liveActivityItem)
            let pagination: [String: Any] = ["has_more": false]
            return ["items": items, "pagination": pagination]
        }
        if path.hasSuffix("/book-agenda") {
            let items: [[String: Any]] = (1...4).map(agendaItem)
            let capabilities: [String: Any] = ["authenticated": true, "can_create": true]
            let pagination: [String: Any] = ["page": 1, "has_more": false]
            return ["items": items, "capabilities": capabilities, "pagination": pagination]
        }
        if path.hasSuffix("/book-agenda/940001") {
            return ["post": agendaItem(1)]
        }
        if path.hasSuffix("/book-agenda/940001/comments") {
            return ["comments": []]
        }
        if path.hasSuffix("/authors") || path.hasSuffix("/publishers") {
            let author = path.hasSuffix("/authors")
            if ProcessInfo.processInfo.environment["MODERN_PARITY_DIRECTORY_PAGES"] == "1" {
                let names = author
                    ? ["Franz Kafka", "Aziz Nesin", "Zülfü Livaneli", "Zygmunt Bauman"]
                    : ["Deniz Yayınları", "Bilgi Yayınevi", "İletişim Yayınları", "İmge Kitabevi"]
                let candidates = names.enumerated().filter {
                    search.isEmpty || $0.element.range(of: search, options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "tr_TR")) != nil
                }
                let requested = max(1, Int(query.first { $0.name == "page" }?.value ?? "1") ?? 1)
                let rows: [[String: Any]] = candidates.dropFirst(requested - 1).prefix(1).map {
                    ["id": String(950100 + $0.offset), "name": $0.element, "slug": "fixture-\($0.offset)", "book_count": 12 + $0.offset]
                }
                return ["items": rows, "pagination": ["page": requested, "pages": max(1, candidates.count), "total": candidates.count]]
            }
            let names = author ? ["Ahmet Hamdi Tanpınar", "Grigori Petrov", "Sabahattin Ali", "Stefan Zweig", "Zygmunt Bauman"] : ["Can Yayınları", "İletişim Yayınları", "Türkiye İş Bankası Kültür Yayınları", "Yapı Kredi Yayınları"]
            var items: [[String: Any]] = []
            for (index, name) in names.enumerated() where search.isEmpty || name.localizedStandardContains(search) {
                var item: [String: Any] = [:]
                item["id"] = String(950000 + index)
                item["name"] = name
                item["slug"] = "fixture-\(index)"
                item["book_count"] = 12 + index
                items.append(item)
            }
            let pagination: [String: Any] = ["page": 1, "pages": 1, "total": names.count]
            return ["items": items, "pagination": pagination]
        }
        if path.hasSuffix("/forums") || path.hasSuffix("/book-categories") { return ["forums": forums, "items": forums] }
        if path.contains("/forums/") && path.hasSuffix("/threads") {
            let threads: [[String: Any]] = (1...6).map(forumThreadItem)
            let pagination: [String: Any] = ["page": 1, "pages": 1]
            return ["threads": threads, "pagination": pagination]
        }
        if path.hasSuffix("/threads/960001/posts") {
            let posts: [[String: Any]] = (1...6).map { value in
                ["id": String(960100 + value), "thread_id": "960001", "user_id": 900002,
                 "username": "Ada", "message": "Kitap hakkında çevrimdışı deneme mesajı \(value).",
                 "post_date": timestamp + value, "can_reply": true, "can_edit": false, "can_delete": false]
            }
            return ["posts": posts, "can_reply": true, "pagination": ["page": 1, "pages": 1]]
        }
        if path.hasSuffix("/members") {
            var entries: [[String: Any]] = [
                ["id": "900002", "username": "Ada", "role_label": "Topluluk üyesi", "message_count": 128, "reaction_score": 356, "avatar_url": ""],
                ["id": "900003", "username": "Deniz Yılmaz", "role_label": "Topluluk üyesi", "message_count": 45, "reaction_score": 91, "avatar_url": ""]
            ]
            if ProcessInfo.processInfo.environment["MODERN_PARITY_PREMIUM_MEMBER"] == "1" {
                entries[0]["is_premium"] = true
                entries[0]["role_type"] = "premium"
                entries[0]["show_verified_badge"] = true
            }
            let matches = entries.filter { search.isEmpty || ($0["username"] as? String ?? "").localizedCaseInsensitiveContains(search) }
            return ["members": matches, "pagination": ["page": 1, "pages": 1, "total": matches.count]]
        }
        if path.hasSuffix("/conversations") {
            if ProcessInfo.processInfo.environment["READING_ROOM_RICH_MESSAGES"] == "1" {
                return ["items": [["id": "980001", "title": "Okuma önerileri", "starter_username": "Ada",
                    "last_message_username": "Ada", "last_message_date": timestamp, "is_unread": true,
                    "participants": [["id": "900002", "username": "Ada", "avatar_url": "", "is_active": true]],
                    "preview": "Birlikte okuyalım. [EMBED content=\"thread-900002\"]https://ekitapligim.com/konular/kitap.900002/[/EMBED]"]],
                    "pagination": ["page": 1, "pages": 1, "total": 1]]
            }
            let items: [[String: Any]] = [
                ["id": "980001", "title": "Okuma önerileri", "starter_username": "Ada", "last_message_username": "Ada",
                 "last_message_date": timestamp, "is_unread": true, "reply_count": 3,
                 "participants": [["id": "900002", "username": "Ada", "avatar_url": "", "is_active": true]],
                 "preview": "Bir sonraki kitabımızı birlikte seçelim."],
                ["id": "980002", "title": "Okuma notları", "starter_username": "Deniz", "last_message_date": timestamp - 500,
                 "participants": [["id": "900003", "username": "Deniz", "avatar_url": "", "is_active": true]], "preview": "Bu bölümün ayrıntıları üzerine konuşalım."]
            ]
            return ["items": items, "pagination": ["page": 1, "pages": 1, "total": 2]]
        }
        if path.hasSuffix("/conversation-detail/980001") {
            let conversation: [String: Any] = ["id": "980001", "title": "Okuma önerileri",
                "starter_username": "Ada", "can_reply": true, "reply_count": 3]
            if ProcessInfo.processInfo.environment["READING_ROOM_RICH_MESSAGES"] == "1" {
                let page = query.first { $0.name == "page" }?.value == "1" ? 1 : 2
                let message: [String: Any] = ["id": String(980100 + page), "conversation_id": 980001,
                    "user_id": 900002, "username": "Ada", "message": page == 1 ? "Önceki sayfadaki mesaj." : "Paylaşılan fotoğraf.",
                    "message_raw": page == 1 ? "Önceki sayfadaki mesaj." : "[ATTACH]21[/ATTACH]",
                    "images": page == 1 ? [] : [["id": "21", "filename": "photo.png"]],
                    "message_date": timestamp + page, "is_mine": false]
                return ["conversation": conversation, "messages": [message],
                        "pagination": ["page": page, "pages": 2, "total": 51]]
            }
            let messages: [[String: Any]] = (1...4).map { value in
                ["id": String(980100 + value), "conversation_id": 980001, "user_id": 900002,
                 "username": "Ada", "message": "Çevrimdışı özel mesaj \(value).",
                 "message_date": timestamp + value, "avatar_url": "", "is_mine": false]
            }
            return ["conversation": conversation, "messages": messages]
        }
        if path.hasSuffix("/books/900042/comments") {
            return ["comments": [], "pagination": ["page": 1, "pages": 1, "total": 0]]
        }
        if path.hasSuffix("/books") {
            let books: [[String: Any]] = (1...8).map(book).filter { item in
                search.isEmpty || ["title", "author", "publisher", "isbn"].contains { key in
                    (item[key] as? String ?? "").localizedCaseInsensitiveContains(search)
                }
            }
            let pagination: [String: Any] = ["page": 1, "pages": 1, "total": books.count]
            return ["books": books, "pagination": pagination]
        }
        if path.contains("/books/") || path.contains("/book-detail/") {
            if let pick = WinterPick.selection.first(where: { $0.id == url.lastPathComponent }) {
                var record = book(1)
                record["id"] = pick.id
                record["title"] = pick.title
                record["author"] = pick.author
                return ["book": record]
            }
            if let requestedID = Int(url.lastPathComponent), (900041...900048).contains(requestedID) {
                return ["book": book(requestedID - 900040)]
            }
            return ["book": book(2)]
        }
        if path.contains("/member-detail/") || path.contains("/members/") {
            var member: [String: Any] = ["id": "900002", "username": "Ada", "role_label": "Topluluk üyesi", "avatar_url": "",
                "can_view_profile": true, "can_follow": true, "can_converse": true, "can_block": true,
                "message_count": 128, "reaction_score": 356, "reading_count": 4, "read_count": 28,
                "listed_count": 44, "want_to_read_count": 10, "favorite_count": 2,
                "about": "Kitaplarla yeni dünyalar keşfediyorum.", "library": library, "last_read_book": library[0]]
            if ProcessInfo.processInfo.environment["MODERN_PARITY_PREMIUM_MEMBER"] == "1" {
                member["is_premium"] = true
                member["role_type"] = "premium"
                member["show_verified_badge"] = true
            }
            if ProcessInfo.processInfo.environment["MODERN_PARITY_LONG_MEMBER_NAME"] == "1" {
                member["username"] = "Kitaplarla Yeni Dünyalar Keşfeden Deniz"
            }
            return ["member": member]
        }
        if path.contains("bootstrap") { return ["enabled": false] }
        return ["items": [], "members": [], "posts": [], "success": true]
    }

    private static func chatMessageItem(_ value: Int) -> [String: Any] {
        var item: [String: Any] = [:]
        item["id"] = 920000 + value
        item["room_id"] = 4
        item["user_id"] = 900002
        item["username"] = "Ada"
        if ProcessInfo.processInfo.environment["MODERN_PARITY_WINTER"] == "1" {
            let role = value % 3
            item["user_id"] = 900002 + role
            item["username"] = ["Ada", "Ece", "Nil"][role]
            item["avatar_url"] = "https://portrait.invalid/reader.png"
            item["is_admin"] = role == 0
            item["is_vip_supporter"] = role == 1
            item["is_premium"] = role == 2
        }
        item["message"] = "\(value). mesaj · Kitaplar üzerine yeni bir sohbet. Uzun cümleler dar ekranda da rahat okunmalı."
        item["can_quote"] = true
        item["can_react"] = true
        item["message_date"] = timestamp + value
        return item
    }

    private static func liveActivityItem(_ value: Int) -> [String: Any] {
        let isAudio = value.isMultiple(of: 2)
        let referencedBook: [String: Any] = ["id": "900042", "title": "Beyaz Zambaklar Ülkesinde", "author": "Grigori Petrov", "cover_url": ""]
        var item: [String: Any] = [:]
        item["id"] = String(930000 + value)
        item["type"] = isAudio ? "audio_started" : "reading"
        item["message"] = isAudio ? "Ada sesli kitabı dinlemeye başladı." : "Ada okumaya başladı."
        item["event_date"] = timestamp + value
        item["actor"] = actor
        item["audio_book_id"] = isAudio ? "101" : ""
        item["app_route"] = isAudio ? "audiobook/101" : "book/900042"
        item["book"] = referencedBook
        return item
    }

    private static func agendaItem(_ value: Int) -> [String: Any] {
        let referencedBook: [String: Any] = ["id": "900042", "title": "Yeni Bir Hikâye", "author": "Örnek Yazar", "cover_url": ""]
        let viewer: [String: Any] = ["can_react": true, "can_bookmark": true,
            "can_comment": ProcessInfo.processInfo.environment["MODERN_PARITY_AGENDA_READ_ONLY"] != "1"]
        var item: [String: Any] = [:]
        item["id"] = String(940000 + value)
        item["type"] = value == 1 ? "quotation" : "standard"
        item["message"] = value == 1 ? "Bir kitap, hayatına yeni bir pencere açabilir." : "Bugün okuduklarımızdan güzel bir öneri paylaşalım."
        item["created_at"] = timestamp + value
        item["actor"] = actor
        item["book"] = referencedBook
        item["viewer"] = viewer
        item["reaction_score"] = 12
        if ModernParityAgendaMediaFixture.enabled { item["attachments"] = ModernParityAgendaMediaFixture.attachments }
        // Opt-in stress content remains inside this DEBUG-only, intercepted transport.
        if value == 1, ProcessInfo.processInfo.environment["MODERN_PARITY_LONG_AGENDA"] == "1" {
            item["type"] = "review"
            item["review_title"] = "Birlikte keşfettiğimiz hikâyeler ve okuma yolculuğumuz"
            item["message"] = "Her yeni kitap başka bir dünyanın kapısını açıyor. Bu uzun değerlendirme, büyük yazılarda da satırları kesilmeden okunabilmeli."
            item["actor"] = ["id": "900002", "username": "Kitaplarla yeni dünyalar keşfeden bir okur", "avatar_url": "", "is_premium": false]
            item["book"] = ["id": "900042", "title": "Birlikte Keşfettiğimiz Hikâyelerin İzinde Uzun Bir Okuma Yolculuğu", "author": "Birbirinden Güzel Hikâyeler Anlatan Örnek Yazar", "cover_url": ""]
        }
        return item
    }

    private static func forumThreadItem(_ value: Int) -> [String: Any] {
        var thread: [String: Any] = [:]
        thread["id"] = String(960000 + value)
        thread["title"] = "Okuma yolculuğumuz \(value)"
        thread["username"] = "Ada"
        thread["reply_count"] = value * 4
        thread["view_count"] = value * 25
        thread["post_date"] = timestamp
        thread["can_reply"] = true
        thread["is_sticky"] = value == 1
        return thread
    }
}
#endif
