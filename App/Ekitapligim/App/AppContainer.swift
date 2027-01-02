import Foundation
import SwiftUI
import UserNotifications
import EkitapligimCore

@MainActor
final class AppContainer: ObservableObject {
    @Published var authState: AuthenticationState = .signedOut {
        didSet {
            if authState != .signedOut { needsSessionRestore = false }
            let previousAccount: String? = { if case .signedIn(let session) = oldValue { return session.username }; return nil }()
            let currentAccount: String? = { if case .signedIn(let session) = authState { return session.username }; return nil }()
            if previousAccount != currentAccount || (currentAccount == nil && oldValue != authState) {
                sessionGeneration = UUID()
                isRefreshingSession = false
                libraryWriteOperations = [:]
                libraryUpdatingBookIDs = []
                libraryMutationErrors = [:]
                libraryItems = []
                libraryGeneration = UUID()
                if previousAccount != nil { notificationReadSync.clear() }
                storeKit.activateAccount(currentAccount)
            }
            activateReaderAccount()
            activateAssistantAccount()
            activateGiftWheelAccount()
            iyzicoCheckout.activate(account: currentAccount)
            readerShop.activate(account: currentAccount)
        }
    }
    private var sessionGeneration = UUID()
    private var needsSessionRestore = true
    private var isRestoringSession = false
    var sessionRevision: UUID { sessionGeneration }
    @Published var selectedTab: AppTab = .home {
        didSet {
            isForumPresented = false
            audioPageRoute = nil
            if selectedTab != .catalog { isCatalogSearchPresented = false }
        }
    }
    @Published var isCatalogSearchPresented = false
    @Published var presentedRoute: AppRoute?
    /// The shop covers the whole screen and returns to the page below it.
    @Published var shopPage: ShopPage?
    private var shopAfterReader: ShopPage?
    private var routeAfterShop: AppRoute?
    /// Audio browsing uses the active page's navigation stack; the expanded player remains modal.
    @Published var audioPageRoute: AppRoute?
    /// Forum opens as main content (not a sheet) when chosen from the menu or discovery.
    @Published var isForumPresented = false
    /// Shelf index for library deep links (`library/{tab}`) presented from profile or sheets.
    @Published var libraryShelfTab: Int = 0
    @Published var pendingProfileLibraryTab: LibraryTab?

    // Android keeps this data at app level so the shell, menu and profile all read the same values.
    @Published private(set) var profileState: ProfileDTO?
    @Published private(set) var subscription: SubscriptionDTO?
    @Published private(set) var readingStats: ReadingStatsDTO?
    @Published private(set) var libraryItems: [LibraryItemDTO] = []
    @Published private(set) var libraryUpdatingBookIDs: Set<Int> = []
    @Published private(set) var libraryMutationErrors: [Int: String] = [:]
    private var libraryWriteOperations: [Int: Set<UUID>] = [:]
    @Published private(set) var readerSyncStates: [Int: ReaderProgressSyncState] = [:]
    private var libraryGeneration = UUID()
    private var activeReaderAccount: String?
    private let readerConnectivity = ReaderProgressConnectivity()
    @Published private(set) var unreadNotifications = 0
    @Published private(set) var unreadMessages = 0
    @Published private(set) var isRefreshingSession = false
    @Published private(set) var blockedUserIDs: Set<Int> = []

    var totalUnread: Int { unreadNotifications + unreadMessages }
    var isSignedIn: Bool { if case .signedIn = authState { return true }; return false }
    var isAdmin: Bool { profileState?.isAdmin ?? (subscription?.isAdminTier ?? false) }
    var isPremium: Bool { subscription?.isPremium ?? (profileState?.isPremium ?? false) }

    var currentlyReading: [LibraryItemDTO] { libraryItems.filter(\.isOnReadingShelf) }
    var finishedBooks: [LibraryItemDTO] { libraryItems.filter(\.isOnFinishedShelf) }
    var wantToRead: [LibraryItemDTO] { libraryItems.filter(\.isOnWantToReadShelf) }
    var favoriteBooks: [LibraryItemDTO] { libraryItems.filter(\.isFavoriteItem) }
    var downloadedBooks: [LibraryItemDTO] { libraryItems.filter(\.isDownloaded) }

    /// The most recently read unfinished book, used by the "Kaldığın yerden devam et" cards.
    var continueReadingItem: LibraryItemDTO? {
        libraryItems.continueReadingItem()
    }

    private var unreadPollTask: Task<Void, Never>?
    private var presencePollTask: Task<Void, Never>?
    private static let unreadPollInterval: Duration = .seconds(60)
    private static let presencePollInterval: Duration = .seconds(150)

    let downloadManager: DownloadManager
    let readerContentLoader: ReaderContentLoader
    let readerBookmarks = ReaderBookmarkStore()
    let readerWrites = ReaderWriteQueue()
    lazy var readerProgressSync: ReaderProgressSync = {
        let directory = (FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support"))
            .appendingPathComponent("ReaderProgress", isDirectory: true)
        let sync = ReaderProgressSync(repository: books, storage: FileReaderProgressStorage(directory: directory), queue: readerWrites)
        sync.didChange = { [weak self] bookID, record, state in
            guard let self else { return }
            self.readerSyncStates[bookID] = state
            self.libraryGeneration = UUID()
            if let record { self.applyReaderRecord(bookID: bookID, record: record) }
        }
        return sync
    }()

    private func activateReaderAccount() {
        let name: String?
        if case .signedIn(let session) = authState { name = session.username } else { name = nil }
        // Token rotation keeps the same reader account. It must not discard sync labels
        // or invalidate a library request already fetching this account's progress.
        guard name != activeReaderAccount else { return }
        activeReaderAccount = name
        readerProgressSync.activate(account: name)
        readerBookmarks.activate(account: name)
        if name != nil {
            readerConnectivity.start { [weak self] in await self?.readerProgressSync.retryPending() }
        } else { readerConnectivity.stop() }
        readerSyncStates = [:]
        libraryGeneration = UUID()
    }

    func prepareReaderProgress(book: BookDTO) async throws -> ReaderPositionDTO? {
        guard let id = Int(book.id) else { throw APIClientError.invalidResponse }
        let position = try await readerProgressSync.prepare(bookID: id)
        readerProgressSync.register(bookID: id, metadata: ReaderBookMetadata(title: book.title, author: book.author,
            coverURL: book.coverUrl, pageCount: book.pageCount))
        return position
    }

    private func applyReaderRecord(bookID: Int, record: SavedReaderProgress) {
        let id = String(bookID)
        let existing = libraryItems.first { $0.bookId == id }
        guard let item = ReaderLibraryProjection.item(bookID: bookID, record: record, existing: existing,
            isDownloaded: downloadManager.localFile(for: id) != nil) else { return }
        upsertLibraryItem(item)
    }

    private func applyLibrary(_ items: [LibraryItemDTO]) {
        libraryItems = items
        for (id, record) in readerProgressSync.records where record.pending { applyReaderRecord(bookID: id, record: record) }
    }
    let config: AppConfig
    // Isolated, additive audio services. Existing authentication and purchasing services remain unchanged.
    private let audioURLSession: URLSession?
    lazy var catalogSearch = CatalogSearchRepository(webBaseURL: config.webBaseURL, session: audioURLSession ?? .shared)
    lazy var homeEditorial: HomeEditorialRepository = {
        HomeEditorialRepository(webBaseURL: config.webBaseURL, session: audioURLSession ?? .shared)
    }()
    lazy var homeNovels = HomeNovelRepository(catalog: books)
    lazy var profileVisitRecorder: ProfileVisitRecorder? = {
        try? ProfileVisitRecorder(webBaseURL: config.webBaseURL, tokens: tokenStore, session: audioURLSession)
    }()
    lazy var audioRepository: AudioRepository? = {
        let client = apiClient
        return try? AudioRepository(webBaseURL: config.webBaseURL, tokens: tokenStore,
            refresh: { rejectedToken in try await client.refreshAccessToken(afterUnauthorized: rejectedToken) },
            session: audioURLSession)
    }()
    lazy var audioPlayback: AudioPlaybackController? = {
        audioRepository.map {
            let controller = AudioPlaybackController(repository: $0)
            controller.onActivityChanged = {
                NotificationCenter.default.post(name: .audioActivityChanged, object: nil)
            }
            return controller
        }
    }()
    var audioAccount: String? {
        if case .signedIn(let session) = authState { return session.username }
        return nil
    }
    let tokenStore: TokenStore
    let apiClient: APIClient
    let assistant: AIAssistantRepository
    lazy var readerAccount: ReaderAccountRepository = {
        let client = apiClient
        return ReaderAccountRepository(webBaseURL: config.webBaseURL, tokens: tokenStore, session: audioURLSession) {
            _ = try await client.refreshAccessToken(afterUnauthorized: $0)
        }
    }()

    lazy var giftWheelModel: GiftWheelModel = {
        let directory = (FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Library/Application Support"))
            .appendingPathComponent("GiftWheel", isDirectory: true)
        let client = apiClient
        let service = GiftWheelRepository(webBaseURL: config.webBaseURL, tokens: tokenStore, refresh: {
            // Reuse the existing coordinated iOS session refresh; the wheel transport remains separate.
            try await client.refreshAssistantIdentity()
        })
        return GiftWheelModel(service: service, pendingStore: FileGiftWheelPendingStore(directory: directory))
    }()

    /// Card payments through the website's iyzico checkout, offered next to the App Store.
    lazy var iyzicoCheckout: IyzicoCheckoutModel = {
        let client = apiClient
        let service = IyzicoCheckoutRepository(webBaseURL: config.webBaseURL, tokens: tokenStore, refresh: { token in
            _ = try await client.refreshAccessToken(afterUnauthorized: token)
        }, session: audioURLSession)
        let model = IyzicoCheckoutModel(service: service) { [weak self] vip in
            guard let self, await self.refreshPremiumStatus() else { return false }
            return vip ? self.subscription?.isVipSupporter == true : self.subscription?.isPremium == true
        }
        model.activate(account: currentAccountName)
        return model
    }()

    /// Shop styles, wallet and daily rewards. Every purchase stays on the website's own pages.
    lazy var readerShop: ReaderShopModel = {
        let client = apiClient
        let service = ReaderShopRepository(webBaseURL: config.webBaseURL, tokens: tokenStore, session: audioURLSession) {
            _ = try await client.refreshAccessToken(afterUnauthorized: $0)
        }
        let model = ReaderShopModel(root: config.webBaseURL, service: service)
        model.isListening = { [weak self] in self?.audioPlayback?.playing == true }
        return model
    }()

    func openShop(_ page: String) { open(route: .shop(page: page)) }

    /// Leaves the shop and continues on one of the app's own screens.
    func leaveShop(to route: AppRoute?) {
        routeAfterShop = route
        shopPage = nil
    }

    func shopClosed() {
        // Premium may have been bought with Jeton and the portrait may have changed.
        Task { await refreshPremiumStatus() }
        guard let route = routeAfterShop else { return }
        routeAfterShop = nil
        open(route: route)
    }

    func readerClosed() {
        guard let page = shopAfterReader else { return }
        shopAfterReader = nil
        shopPage = page
    }

    private var currentAccountName: String? {
        if case .signedIn(let session) = authState { return session.username }
        return nil
    }

    /// A guest's first launch has no account change, yet frames and promoted requests are needed.
    func activateReaderShop() { readerShop.activate(account: currentAccountName) }

    private func activateGiftWheelAccount() {
        if case .signedIn(let session) = authState { giftWheelModel.controller.activate(account: session.username) }
        else { giftWheelModel.controller.activate(account: nil) }
    }
    lazy var assistantModel = AIAssistantModel(repository: assistant)

    func activateAssistantAccount() {
        if case .signedIn(let session) = authState { assistantModel.activate(account: session.username) }
        else { assistantModel.activate(account: nil) }
    }
    let books: BookRepository
    let site: SiteRepository
    let directories: DirectoryRepository
    let bookRequests: BookRequestsRepository
    let conversations: ConversationsRepository
    let members: MembersRepository
    let presence: PresenceRepository
    let auth: AuthRepository
    let account: AccountRepository
    let safety: SafetyRepository
    let purchases: PurchaseRepository
    let storeKit: StoreKitPurchaseService
    let community: CommunityRepository
    let profile: ProfileRepository
    let notifications: NotificationsRepository
    let notificationReadSync: NotificationReadSyncService
    let subscriptions: SubscriptionRepository
    let readingStatsRepository: ReadingStatsRepository
    let bookAgenda: BookAgendaRepository
    let chat: ChatRepository
    let liveActivity: LiveActivityRepository
    let pushManager: PushNotificationManager

    init(apiSession: URLSession? = nil, tokenStore suppliedTokenStore: (any TokenStore)? = nil) {
        let apiURL = Bundle.main.urlValue(for: "EKITAPLIGIM_API_BASE_URL")
            ?? URL(string: "https://ekitapligim.com/ios-api/v1/")
            ?? URL(fileURLWithPath: "/invalid-api-config")
        let webURL = URL(string: "https://ekitapligim.com/")
            ?? URL(fileURLWithPath: "/invalid-web-config")
        let environment = Bundle.main.environmentValue(for: "EKITAPLIGIM_ENVIRONMENT")
        let config = AppConfig(environment: environment, apiBaseURL: apiURL, webBaseURL: webURL)
        let tokenStore: any TokenStore = suppliedTokenStore ?? KeychainTokenStore(service: "com.ekitapligim.app")
        let sessionLifecycle = SessionLifecycleHandlers()
        let apiClient = APIClient(config: config, session: apiSession ?? .shared, tokenProvider: tokenStore, assistantSession: apiSession, sessionLifecycle: sessionLifecycle)
        let fileTransfer = ValidatedBookFileTransfer(tokenProvider: tokenStore, apiBaseURL: apiURL,
            refreshAccessToken: { token in try await apiClient.refreshAccessToken(afterUnauthorized: token) })

        self.config = config
        self.audioURLSession = apiSession
        self.tokenStore = tokenStore
        self.apiClient = apiClient
        self.assistant = AIAssistantRepository(client: apiClient, guestKeys: AIGuestKeyStore())
        self.downloadManager = DownloadManager(transfer: fileTransfer)
        self.readerContentLoader = ReaderContentLoader(transfer: fileTransfer)
        self.books = BookRepository(apiClient: apiClient)
        self.site = SiteRepository(apiClient: apiClient)
        self.directories = DirectoryRepository(apiClient: apiClient)
        self.bookRequests = BookRequestsRepository(apiClient: apiClient)
        self.conversations = ConversationsRepository(apiClient: apiClient)
        self.members = MembersRepository(apiClient: apiClient)
        self.presence = PresenceRepository(apiClient: apiClient)
        self.auth = AuthRepository(apiClient: apiClient)
        self.account = AccountRepository(apiClient: apiClient)
        self.safety = SafetyRepository(apiClient: apiClient)
        let purchases = PurchaseRepository(apiClient: apiClient)
        self.purchases = purchases
        self.storeKit = StoreKitPurchaseService(purchaseRepository: purchases)
        self.community = CommunityRepository(apiClient: apiClient)
        self.profile = ProfileRepository(apiClient: apiClient)
        let notifications = NotificationsRepository(apiClient: apiClient)
        self.notifications = notifications
        self.notificationReadSync = NotificationReadSyncService(repository: notifications)
        self.subscriptions = SubscriptionRepository(apiClient: apiClient)
        self.readingStatsRepository = ReadingStatsRepository(apiClient: apiClient)
        self.bookAgenda = BookAgendaRepository(apiClient: apiClient)
        self.chat = ChatRepository(apiClient: apiClient)
        self.liveActivity = LiveActivityRepository(apiClient: apiClient)
        self.pushManager = PushNotificationManager(apiClient: apiClient)
        self.pushManager.setRouteHandler { [weak self] route in
            self?.open(route: route)
        }
        self.pushManager.setReadHandler { [weak self] target in
            Task { @MainActor in
                guard let self else { return }
                switch target {
                case .alert(let id):
                    try? await self.notificationReadSync.markAlertRead(id)
                case .conversation(let id):
                    try? await self.notificationReadSync.markConversationRead(id)
                }
            }
        }
        self.notificationReadSync.countsDidChange = { [weak self] counts in
            self?.applyCounts(counts)
        }
        self.storeKit.entitlementDidChange = { [weak self] in
            _ = await self?.refreshPremiumStatus()
        }
        sessionLifecycle.configure(
            onRefreshed: { [weak self] session in
                await self?.syncAuthSession(session)
            },
            onInvalidated: { [weak self] in
                await self?.reconcileAuthStateWithKeychain()
            }
        )
    }

    func bootstrap() async {
        guard needsSessionRestore, !isRestoringSession else { return }
        isRestoringSession = true
        defer { isRestoringSession = false }
        let generation = sessionGeneration
        do {
            try config.validateForRelease()
        } catch {
            needsSessionRestore = false
            authState = .signedOut
            return
        }

        let persisted: Session?
        do {
            persisted = try await loadPersistedSession()
        } catch {
            // Keychain may be unavailable before the device's first unlock. Retry
            // on foreground activation without deleting or replacing its contents.
            return
        }
        guard generation == sessionGeneration, !Task.isCancelled else { return }
        needsSessionRestore = false
        guard let session = persisted else { return }

        authState = .signedIn(session)
        downloadManager.restoreDownloads()
        storeKit.startObservingTransactions()
        await refreshSessionData()
        guard isSignedIn else { return }
        await storeKit.refreshEntitlements()
        startUnreadPolling()
        startPresencePolling()
        await touchPresence()
        await pushManager.requestPermissionAndRegister()
    }

    private func loadPersistedSession() async throws -> Session? {
        do {
            return try await tokenStore.loadSession()
        } catch {
            try await Task.sleep(for: .milliseconds(250))
            return try await tokenStore.loadSession()
        }
    }

    func syncAuthSession(_ session: Session) async {
        let generation = sessionGeneration
        guard let stored = try? await tokenStore.loadSession(), stored == session,
              sessionGeneration == generation, case .signedIn(let current) = authState,
              current.belongsToSameAccount(as: session) else { return }
        authState = .signedIn(session)
    }

    func markRemoteSessionInvalidated() {
        guard isSignedIn else { return }
        stopUnreadPolling()
        stopPresencePolling()
        pushManager.forgetRegistrationAfterSessionLoss()
        authState = .expired
        clearSessionData()
    }

    func reconcileAuthStateWithKeychain() async {
        guard isSignedIn else { return }
        let generation = sessionGeneration
        let persisted: Session?
        do { persisted = try await tokenStore.loadSession() }
        catch { return } // An inaccessible Keychain is not an absent session.
        guard generation == sessionGeneration, isSignedIn else { return }
        if persisted == nil {
            markRemoteSessionInvalidated()
        } else if case .signedIn(let session) = authState, let persisted, persisted != session,
                  session.belongsToSameAccount(as: persisted) {
            authState = .signedIn(persisted)
        }
    }

    // MARK: - Oturum verisi

    /// Loads everything the shell and profile need in one pass; each call degrades independently.
    func refreshSessionData() async {
        guard isSignedIn, !Task.isCancelled else { return }
        let generation = sessionGeneration
        // Each library fetch gets its own revision. An older session refresh must not
        // overwrite a later library refresh or a reader position recorded while it awaits.
        let readingGeneration = UUID()
        libraryGeneration = readingGeneration
        isRefreshingSession = true
        defer { if generation == sessionGeneration { isRefreshingSession = false } }

        async let profileResult = try? profile.profile()
        async let subscriptionResult = try? subscriptions.subscription()
        async let libraryResult = try? books.library()
        async let statsResult = try? readingStatsRepository.stats()
        async let countsResult = try? notifications.counts()
        async let blockedResult = try? safety.blockedMembers()

        let (loadedProfile, loadedSubscription, loadedLibrary, loadedStats, counts, blocked) = await (
            profileResult, subscriptionResult, libraryResult, statsResult, countsResult, blockedResult
        )

        guard generation == sessionGeneration, isSignedIn, !Task.isCancelled else { return }

        if let loadedProfile { profileState = loadedProfile }
        if let loadedSubscription { subscription = loadedSubscription }
        if let loadedLibrary, readingGeneration == libraryGeneration {
            applyLibrary(loadedLibrary.items)
        }
        // The dedicated route may not be deployed yet, in which case the profile payload carries the stats.
        readingStats = loadedStats.flatMap { $0 } ?? loadedProfile?.readingStats ?? readingStats
        if let counts { applyCounts(counts) }
        if let blocked {
            blockedUserIDs = Set(blocked.members.compactMap { Int($0.id) })
        }
    }

    func refreshUnreadCounts() async {
        let generation = sessionGeneration
        guard isSignedIn, let counts = try? await notifications.counts(),
              generation == sessionGeneration, isSignedIn, !Task.isCancelled else { return }
        applyCounts(counts)
    }

    @discardableResult
    func refreshPremiumStatus() async -> Bool {
        let generation = sessionGeneration
        guard isSignedIn, let updated = try? await subscriptions.subscription(),
              generation == sessionGeneration, isSignedIn, !Task.isCancelled else { return false }
        subscription = updated
        return true
    }

    @discardableResult
    func refreshLibrary() async -> Bool {
        guard isSignedIn, !Task.isCancelled else { return false }
        let sessionRevision = sessionGeneration
        await readerProgressSync.retryPending()
        guard sessionRevision == sessionGeneration, isSignedIn, !Task.isCancelled else { return false }
        let generation = UUID()
        libraryGeneration = generation
        guard let page = try? await books.library(), generation == libraryGeneration,
              sessionRevision == sessionGeneration, isSignedIn, !Task.isCancelled else { return false }
        applyLibrary(page.items)
        return true
    }

    func patchLibraryItem(_ bookID: String, transform: (LibraryItemDTO) -> LibraryItemDTO) {
        guard let index = libraryItems.firstIndex(where: { $0.bookId == bookID }) else { return }
        libraryItems[index] = transform(libraryItems[index])
    }

    func upsertLibraryItem(_ item: LibraryItemDTO) {
        libraryItems.removeAll { $0.bookId == item.bookId }
        libraryItems.insert(item, at: 0)
    }

    func updateBookShelf(book: BookDTO, state: String) async throws {
        guard ["OKUYORUM", "OKUYACAGIM", "OKUDUM", "NONE"].contains(state) else { throw APIClientError.invalidResponse }
        try await changeBookLibrary(book: book, change: .shelf(state))
    }

    func setBookFavorite(book: BookDTO, isFavorite: Bool) async throws {
        try await changeBookLibrary(book: book, change: .favorite(isFavorite))
    }

    /// Called after authorized reader content is displayed, never by a download or preview tap.
    func markBookReading(book: BookDTO) async -> Bool {
        do {
            try await changeBookLibrary(book: book, change: .readingStarted)
            return true
        } catch { return false }
    }

    private enum BookLibraryChange: Sendable { case shelf(String), favorite(Bool), readingStarted }

    private func changeBookLibrary(book: BookDTO, change: BookLibraryChange) async throws {
        guard isSignedIn, let bookID = Int(book.id), bookID > 0 else { throw APIClientError.invalidResponse }
        let accountRevision = sessionGeneration
        let operationID = UUID()
        libraryWriteOperations[bookID, default: []].insert(operationID)
        libraryUpdatingBookIDs.insert(bookID)
        libraryMutationErrors[bookID] = nil
        libraryGeneration = UUID()
        defer {
            libraryWriteOperations[bookID]?.remove(operationID)
            if libraryWriteOperations[bookID]?.isEmpty != false {
                libraryWriteOperations[bookID] = nil
                libraryUpdatingBookIDs.remove(bookID)
            }
        }

        // Share the reader's queue: a shelf request must read progress after preceding writes finish.
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            readerWrites.enqueue { [self] in
                do {
                    guard accountRevision == sessionGeneration, isSignedIn else { throw CancellationError() }
                    let existing = libraryItems.first { $0.bookId == book.id }
                    let item = existing ?? LibraryItemDTO(bookId: book.id, shelfState: "NONE", progressPercent: 0,
                        lastReadPage: 0, isDownloaded: downloadManager.localFile(for: book.id) != nil,
                        isFavorite: false, title: book.title, author: book.author, coverUrl: book.coverUrl, pageCount: book.pageCount)
                    let progress = item.readingProgressForShelfUpdate
                    let updated: LibraryItemDTO
                    switch change {
                    case .favorite(let value):
                        try await books.setLibraryFavorite(bookID: bookID, isFavorite: value)
                        // Old servers represented a favorite as a shelf. Remove that legacy marker,
                        // retaining any independently inferred reading state and the exact position.
                        let current = libraryItems.first { $0.bookId == book.id } ?? item
                        let isLegacyFavorite = ["FAVORI", "FAVORITE", "FAV"].contains(current.normalizedShelfState)
                        let shelf = isLegacyFavorite ? current.displayShelfStateForMenu : current.shelfState
                        updated = current.updating(shelfState: shelf.isEmpty ? "NONE" : shelf, isFavorite: value)
                    case .shelf(let state):
                        try await books.updateLibraryItem(bookID: bookID, shelfState: state,
                            progressPercent: progress.percent, lastReadPage: progress.page)
                        let current = libraryItems.first { $0.bookId == book.id } ?? item
                        updated = current.updating(shelfState: state, isFavorite: item.isFavoriteItem)
                    case .readingStarted:
                        if item.isOnFinishedShelf || item.normalizedShelfState == "OKUYORUM" || item.normalizedShelfState == "READING" {
                            NotificationCenter.default.post(name: .libraryActivityChanged, object: nil)
                            continuation.resume()
                            return
                        }
                        try await books.updateLibraryItem(bookID: bookID, shelfState: "OKUYORUM",
                            progressPercent: progress.percent, lastReadPage: progress.page)
                        let current = libraryItems.first { $0.bookId == book.id } ?? item
                        updated = current.updating(shelfState: "OKUYORUM", isFavorite: item.isFavoriteItem,
                            lastReadAt: Int(Date().timeIntervalSince1970))
                    }
                    guard accountRevision == sessionGeneration, isSignedIn else { throw CancellationError() }
                    // Reject any library GET that began before this acknowledged write.
                    libraryGeneration = UUID()
                    upsertLibraryItem(updated)
                    NotificationCenter.default.post(name: .libraryActivityChanged, object: nil)
                    continuation.resume()
                } catch {
                    if accountRevision == sessionGeneration, !(error is CancellationError) {
                        libraryMutationErrors[bookID] = L10n.libraryUpdateFailed
                    }
                    continuation.resume(throwing: error)
                }
            }
        }
    }

    func updateProfile(_ updated: ProfileDTO) {
        profileState = updated
    }

    func updateReadingStats(_ updated: ReadingStatsDTO) {
        readingStats = updated
    }

    private func applyCounts(_ counts: NotificationCountsDTO) {
        unreadNotifications = max(counts.unread, 0)
        unreadMessages = max(counts.conversationsUnread ?? 0, 0)
        let total = totalUnread
        Task {
            try? await UNUserNotificationCenter.current().setBadgeCount(total)
        }
    }

    func startUnreadPolling() {
        unreadPollTask?.cancel()
        unreadPollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.unreadPollInterval)
                if Task.isCancelled { return }
                await self?.refreshUnreadCounts()
            }
        }
    }

    func stopUnreadPolling() {
        unreadPollTask?.cancel()
        unreadPollTask = nil
    }

    func startPresencePolling() {
        presencePollTask?.cancel()
        presencePollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.presencePollInterval)
                if Task.isCancelled { return }
                await self?.touchPresence()
            }
        }
    }

    func stopPresencePolling() {
        presencePollTask?.cancel()
        presencePollTask = nil
    }

    func touchPresence() async {
        guard isSignedIn else { return }
        _ = try? await presence.touch()
    }

    /// Called when the scene becomes active again so badges are never stale on return.
    func handleScenePhaseActive() {
        Task {
            if needsSessionRestore { await bootstrap() }
            await reconcileAuthStateWithKeychain()
            guard isSignedIn else { return }
            startUnreadPolling()
            startPresencePolling()
            await pushManager.registerIfAuthorized()
            await storeKit.refreshEntitlements()
            await notificationReadSync.retryPending()
            await refreshUnreadCounts()
            await refreshLibrary()
            await touchPresence()
        }
    }

    func handleScenePhaseBackground() {
        stopPresencePolling()
        ReaderBackgroundCheckpoint.run { await self.readerProgressSync.retryPending() }
    }

    private func clearSessionData() {
        stopUnreadPolling()
        stopPresencePolling()
        profileState = nil
        subscription = nil
        readingStats = nil
        libraryItems = []
        unreadNotifications = 0
        unreadMessages = 0
        blockedUserIDs = []
        notificationReadSync.clear()
        Task {
            try? await UNUserNotificationCenter.current().setBadgeCount(0)
        }
    }

    func signIn(username: String, password: String, acceptedTermsVersion: String) async throws {
        authState = .authenticating
        do {
            let response = try await auth.login(
                username: username,
                password: password,
                acceptedTermsVersion: acceptedTermsVersion
            )
            try await applyAuthResponse(response)
        } catch {
            authState = .signedOut
            throw error
        }
    }

    func signInWithApple(identityToken: String, authorizationCode: String, nonce: String) async throws {
        authState = .authenticating
        do {
            let response = try await auth.signInWithApple(identityToken: identityToken, authorizationCode: authorizationCode, nonce: nonce)
            try await applyAuthResponse(response)
        } catch {
            authState = .signedOut
            throw error
        }
    }

    func signInWithGoogle(idToken: String, username: String? = nil) async throws {
        authState = .authenticating
        do {
            let response = try await auth.signInWithGoogle(idToken: idToken, username: username)
            try await applyAuthResponse(response)
        } catch {
            authState = .signedOut
            throw error
        }
    }

    func register(username: String, email: String, password: String, acceptedTermsVersion: String) async throws {
        authState = .authenticating
        do {
            let response = try await auth.register(
                username: username,
                email: email,
                password: password,
                acceptedTermsVersion: acceptedTermsVersion
            )
            try await applyAuthResponse(response)
        } catch {
            authState = .signedOut
            throw error
        }
    }

    func requestPasswordReset(email: String) async throws {
        try await auth.forgotPassword(email: email)
    }

    @discardableResult
    func blockAndReport(
        userID: Int,
        sourceType: UGCContentType,
        sourceID: Int,
        reason: UGCReportReason,
        details: String = ""
    ) async throws -> BlockMemberResponseDTO {
        let response = try await safety.blockMember(
            userID: userID,
            sourceType: sourceType,
            sourceID: sourceID,
            reason: reason,
            details: details
        )
        blockedUserIDs.insert(userID)
        return response
    }

    func rememberBlockedUser(_ userID: Int) {
        blockedUserIDs.insert(userID)
    }

    func forgetBlockedUser(_ userID: Int) {
        blockedUserIDs.remove(userID)
    }

    /// Replaces the local ignore cache after loading the authoritative server list.
    func replaceBlockedUsers(_ userIDs: Set<Int>) {
        blockedUserIDs = userIDs
    }

    func updatePassword(currentPassword: String, newPassword: String) async throws {
        let generation = sessionGeneration
        guard case .signedIn(let original) = authState else { throw APIClientError.authenticationRequired }
        let response = try await account.updatePassword(currentPassword: currentPassword, newPassword: newPassword)
        // The API may have refreshed the access token while changing the password.
        // Never restore a logged-out account or replace a new user's session.
        guard let current = try await tokenStore.loadSession(), generation == sessionGeneration,
              original.belongsToSameAccount(as: current) else { throw APIClientError.authenticationRequired }
        let changed = Session(accessToken: response.accessToken, refreshToken: response.refreshToken,
                              username: response.user.username, userID: response.user.userId)
        guard current.belongsToSameAccount(as: changed),
              try await tokenStore.replaceSession(changed, ifMatching: current),
              generation == sessionGeneration else { throw APIClientError.authenticationRequired }
        await syncAuthSession(changed)
        guard generation == sessionGeneration else { throw APIClientError.authenticationRequired }
        await refreshSessionData()
    }

    func requestAccountDeletion(currentPassword: String?, reason: String?) async throws {
        try await account.requestAccountDeletion(currentPassword: currentPassword, reason: reason)
        try? readerProgressSync.eraseCurrentAccount()
        try? giftWheelModel.controller.eraseCurrentAccount()
        await clearLocalSession()
        presentedRoute = nil
        selectedTab = .profile
    }

    private func applyAuthResponse(_ response: AuthResponseDTO) async throws {
        let session = Session(
            accessToken: response.accessToken,
            refreshToken: response.refreshToken,
            username: response.user.username,
            userID: response.user.userId
        )
        try await tokenStore.save(session: session)
        authState = .signedIn(session)
        storeKit.startObservingTransactions()
        await refreshSessionData()
        await storeKit.refreshEntitlements()
        startUnreadPolling()
        startPresencePolling()
        await touchPresence()
        await pushManager.requestPermissionAndRegister()
    }

    func logout() async {
        // Device deregistration needs the bearer that logout is about to revoke.
        await pushManager.unregisterToken()
        try? await auth.logout()
        await clearLocalSession()
    }

    private func clearLocalSession() async {
        needsSessionRestore = false
        await pushManager.unregisterToken()
        storeKit.stopObservingTransactions()
        downloadManager.removeAllDownloads()
        do { try await tokenStore.clear() }
        catch {
            // A Keychain item that survives logout would sign the user back in on the
            // next launch; retry once before giving up.
            try? await tokenStore.clear()
        }
        // Responses for the previous account (profile, library, covers behind auth)
        // must not be served from the shared cache to the next account.
        URLCache.shared.removeAllCachedResponses()
        GoogleSignInService.signOut()
        authState = .signedOut
        clearSessionData()
    }

    func open(route: AppRoute) {
        switch route {
        case .shop(let page):
            if ReaderShopPolicy.isPromotion(page), !isSignedIn { return open(route: .login) }
            if case .reader = presentedRoute {
                shopAfterReader = ShopPage(page: page)
                presentedRoute = nil
            } else { shopPage = ShopPage(page: page) }
            return
        case .audiobooks, .audiobook, .audioLibrary:
            presentedRoute = nil
            audioPageRoute = route
            return
        default:
            break
        }
        if case .library(let tab) = route {
            libraryShelfTab = tab
            pendingProfileLibraryTab = LibraryTab(index: tab)
            presentedRoute = nil
            selectedTab = .profile
            return
        }
        if let tab = AppTab(route: route) {
            presentedRoute = nil
            selectedTab = tab
            return
        }
        if route == .forum {
            presentedRoute = nil
            audioPageRoute = nil
            isForumPresented = true
            return
        }
        presentedRoute = route
    }
}

/// Every visit gets its own identity, so the same page can be opened twice in a row.
struct ShopPage: Identifiable, Equatable {
    let id = UUID()
    let page: String
}

/// The six bottom-bar destinations. Forum, personal library and directories stay in the side menu.
enum AppTab: Hashable, CaseIterable {
    case home
    case catalog
    case agenda
    case flow
    case requests
    case profile

    init?(route: AppRoute) {
        switch route {
        case .home: self = .home
        case .catalog: self = .catalog
        case .bookAgenda: self = .agenda
        case .liveActivity: self = .flow
        case .requests: self = .requests
        case .profile: self = .profile
        default: return nil
        }
    }

    var title: String {
        switch self {
        case .home: L10n.tabHome
        case .catalog: L10n.tabCatalog
        case .agenda: L10n.tabAgenda
        case .flow: L10n.tabFlow
        case .requests: L10n.tabRequests
        case .profile: L10n.tabProfile
        }
    }

    var systemImage: String {
        switch self {
        case .home: "house.fill"
        case .catalog: "books.vertical.fill"
        case .agenda: "text.book.closed.fill"
        case .flow: "bolt.fill"
        case .requests: "heart.fill"
        case .profile: "person.crop.circle.fill"
        }
    }

    var accessibilityIdentifier: String {
        switch self {
        case .home: "primary-tab-home"
        case .catalog: "primary-tab-catalog"
        case .agenda: "primary-tab-agenda"
        case .flow: "primary-tab-flow"
        case .requests: "primary-tab-requests"
        case .profile: "primary-tab-profile"
        }
    }
}

private extension Bundle {
    func urlValue(for key: String) -> URL? {
        guard let value = object(forInfoDictionaryKey: key) as? String else { return nil }
        return URL(string: value)
    }

    func environmentValue(for key: String) -> AppEnvironment {
        guard let value = object(forInfoDictionaryKey: key) as? String else { return .production }
        return AppEnvironment(rawValue: value) ?? .production
    }
}
