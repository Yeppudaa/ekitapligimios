import SwiftUI
import EkitapligimCore

/// Profilim — mirrors the Android `ProfileScreen` layout section by section.
@MainActor
struct ProfileView: View {
    @Environment(\.winter) private var winter
    @State private var manage = false
    @State private var selectedAccountAction: String?
    @State private var accountDestination: AppRoute?
    @State private var confirmLogout = false
    @EnvironmentObject private var container: AppContainer
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var section: ProfileSection = .profile
    @State private var posts: [ForumPostDTO] = []
    @State private var isLoadingPosts = false
    @State private var postsFailed = false
    @State private var postsSession: UUID?
    @State private var errorMessage: String?
    @State private var authSheetMode: AuthFormMode?
    @State private var route: ProfileRoute?
    @State private var libraryRefreshSession: UUID?
    @StateObject private var shelf = ReaderShelf()

    private var profile: ProfileDTO? { container.profileState }
    private var stats: ReadingStatsDTO? { container.readingStats }
    private var subscription: SubscriptionDTO? { container.subscription }

    var body: some View {
        ZStack {
            if winter { Winter.paper.ignoresSafeArea() } else { EKitapligimPageBackground() }
            if container.isSignedIn {
                signedInContent
            } else {
                GuestProfilePrompt(
                    statusMessage: {
                        if case .expired = container.authState { return L10n.profileSessionExpired }
                        return nil
                    }(),
                    onLogin: { authSheetMode = .login },
                    onRegister: { authSheetMode = .register }
                )
            }
        }
        .navigationTitle(L10n.profileScreenTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if container.isSignedIn, profile?.canEdit != false {
                // Keep Edit in a separate native slot from the shell menu.
                ToolbarItem(placement: .topBarLeading) {
                    Button { route = .edit } label: {
                        Text(L10n.commonEdit)
                            .font(.caption.weight(.bold))
                            .foregroundStyle(EKitapligimPalette.profileTealDeep)
                            .padding(.horizontal, 8)
                            .frame(minHeight: 44)
                    }
                    .accessibilityIdentifier("profile.edit")
                }
            }
        }
        .fullScreenCover(isPresented: $manage, onDismiss: performAccountAction) {
            if let profile {
                ReaderAccountPanel(profile: profile, service: container.readerAccount, exit: {
                    selectedAccountAction = $0
                    manage = false
                }, navigate: {
                    accountDestination = $0
                    manage = false
                }).id(container.sessionRevision)
            }
        }
        .confirmationDialog(AccountL10n.text("signOut"), isPresented: $confirmLogout, titleVisibility: .visible) {
            Button(L10n.profileLogout, role: .destructive) { Task { await container.logout() } }
            Button(L10n.commonCancel, role: .cancel) {}
        }
        .sheet(item: $authSheetMode) { mode in
            LoginView(initialMode: mode)
        }
        .navigationDestination(item: $route) { destination in
            switch destination {
            case .edit: ProfileEditView()
            case .stats: StatsView()
            case .library(let tab): LibraryView(initialTab: tab)
            case .downloads: DownloadsView()
            case .requests: BookRequestsView()
            case .comments: MyCommentsView()
            case .audioComments: MyAudioCommentsView(repository: container.profile).id(container.sessionRevision)
            case .notifications: NotificationsView()
            case .messages: ConversationsView()
            case .premium: PremiumView()
            case .settings: SettingsView()
            case .blockedMembers: BlockedMembersView()
            case .deleteAccount: DeleteAccountView()
            case .security:
                AccountSecurityView(currentEmail: profile?.email ?? "") {
                    Task { await container.refreshSessionData() }
                }
            }
        }
        .onChange(of: container.pendingProfileLibraryTab) { _, tab in
            guard let tab else { return }
            route = .library(tab)
            container.pendingProfileLibraryTab = nil
        }
        .task(id: container.sessionRevision) {
            resetAccountScopedState()
            await initialLoad()
            await refreshLibraryIfNeeded()
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { Task { await refreshLibraryIfNeeded() } }
        }
        .refreshable { await refresh() }
    }

    /// Posts belong to one account; signing in as someone else must never show them.
    private func resetAccountScopedState() {
        guard postsSession != container.sessionRevision else { return }
        selectedAccountAction = nil
        accountDestination = nil
        manage = false
        confirmLogout = false
        postsSession = container.sessionRevision
        posts = []
        postsFailed = false
        isLoadingPosts = false
        errorMessage = nil
        section = .profile
    }

    private var signedInContent: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 16) {
                if let errorMessage {
                    EKInlineError(message: errorMessage, retryTitle: L10n.commonRetry) {
                        Task { await refresh() }
                    }
                }

                VStack(spacing: winter ? 0 : 16) {
                    ProfileHero(profile: profile, subscription: subscription, edit: { route = .edit },
                                logout: { confirmLogout = true }) { membershipButtons }
                    if !winter { membershipButtons }
                ProfileStatsBand(
                    profile: profile,
                    readingCount: container.currentlyReading.count,
                    finishedCount: container.finishedBooks.count,
                    listedCount: container.libraryItems.count,
                    onShelfTap: { route = .library($0) }
                    )
                }
                ShopPocket { container.openShop($0) }
                if let id = profile?.id {
                    ReaderShowcase(shelf: shelf, userID: id, onShop: { container.openShop($0) },
                                   onNative: { container.open(route: $0) })
                }
                sectionTabs
                sectionContent
            }
            .padding(.horizontal, winter ? 12 : 18)
            .padding(.top, 6)
            .padding(.bottom, 34)
            .floatingLauncherClearance()
        }
        .accessibilityIdentifier("profile.scroll")
        .onChange(of: route) { _, destination in if destination != nil { manage = false } }
        .membershipFlow(container.iyzicoCheckout, enabled: route == nil) { route = .premium }
    }

    private func performAccountAction() {
        defer { selectedAccountAction = nil; accountDestination = nil }
        guard container.isSignedIn, postsSession == container.sessionRevision else { return }
        if let accountDestination { container.open(route: accountDestination); return }
        switch selectedAccountAction {
        case "details": route = .edit
        case "books": route = .library(.reading)
        case "audio": container.open(route: .audioLibrary(tab: "saved"))
        case "subscriptions": subscriptions()
        case "premium": route = .premium
        case "alerts": route = .notifications
        case "stats": route = .stats
        case "messages": route = .messages
        case "comments": route = .comments
        case "requests": route = .requests
        case "logout": confirmLogout = true
        default: break
        }
    }

    private func subscriptions() {
        Task { await container.iyzicoCheckout.presentMembership(from: .profile) }
    }

    private var membershipButtons: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 10) { membershipActions }.fixedSize(horizontal: true, vertical: false)
            VStack(spacing: 5) { membershipActions }
        }.frame(maxWidth: .infinity)
    }

    @ViewBuilder private var membershipActions: some View {
        Button { manage = true } label: {
            WinterPill(text: AccountL10n.text("heading"), icon: "gearshape.fill", compact: true)
        }.buttonStyle(.plain).disabled(profile == nil).accessibilityIdentifier("profile.manage")
        Button(action: subscriptions) {
            Label(WinterL10n.text("portrait.subscriptions"), systemImage: "crown")
                .font(Winter.sans(13, bold: true)).padding(.horizontal, 14).frame(minHeight: 44)
                .foregroundStyle(Winter.navy).background(LinearGradient(colors: [Color(hex: 0xFFE6A9), Color(hex: 0xF4C36E)],
                    startPoint: .leading, endPoint: .trailing), in: Capsule())
        }.buttonStyle(.plain).accessibilityIdentifier("profile.membership")
    }

    // MARK: Sekmeler

    private func select(_ item: ProfileSection) {
        section = item
        if item == .posts { Task { await loadPostsIfNeeded() } }
    }

    private var sectionTabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 9) {
                ForEach(ProfileSection.allCases.filter { $0 != .audio || container.audioRepository != nil }) { item in
                    if winter {
                        Button { select(item) } label: {
                            Label(item.title, systemImage: item.icon).font(Winter.sans(14, bold: true))
                                .padding(.horizontal, 12).frame(minHeight: 46)
                                .foregroundStyle(section == item ? Winter.gold : Color(hex: 0x465E75))
                                .background(section == item ? Winter.navy : .clear)
                                .overlay(alignment: .bottom) { if section == item { Winter.gold.frame(height: 3) } }
                                .clipShape(UnevenRoundedRectangle(topLeadingRadius: 13, topTrailingRadius: 13))
                        }.buttonStyle(.plain).accessibilityAddTraits(section == item ? .isSelected : [])
                    } else { EKChip(title: item.title, isSelected: section == item) { select(item) } }
                }
            }
            .padding(.vertical, 2)
        }
        .accessibilityLabel(L10n.profileSectionTabsAccessibility)
    }

    @ViewBuilder private var sectionContent: some View {
        switch section {
        case .profile: profileSection
        case .library: librarySection
        case .posts: postsSection
        case .activity: activitySection
        case .about: aboutSection
        case .badges: badgesSection
        case .audio: audioProfileSection
        }
    }

    // MARK: Profil sekmesi

    private var profileSection: some View {
        VStack(alignment: .leading, spacing: 16) {
            if !winter {
                ReadingSummaryStrip(readingCount: container.currentlyReading.count,
                                    finishedCount: container.finishedBooks.count, listedCount: container.libraryItems.count)
                ReadingAchievementCard(stats: effectiveStats) { route = .stats }
                DailyLimitSection(subscription: subscription, isAdmin: container.isAdmin)
            }
            ModernProfileBooksSection(onLibrary: { route = .library($0) },
                onDownloads: { route = .downloads }, onComments: { route = .comments }, onJourney: { route = .stats })
            audioProfileSection
            if winter {
                ReadingAchievementCard(stats: effectiveStats) { route = .stats }
                DailyLimitSection(subscription: subscription, isAdmin: container.isAdmin)
            }
            actionGrid
            PremiumMembershipCard(subscription: subscription, isPremium: container.isPremium) { route = .premium }
            ProfileMetricsRow(profile: profile)
            ProfileInfoCard(profile: profile)
            accountActions
        }
    }

    private var actionGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: dynamicTypeSize.isAccessibilitySize ? 1 : 2), spacing: 10) {
            EKActionTile(title: L10n.profileActionBookRequests, systemImage: "sparkles") { route = .requests }
            EKActionTile(
                title: L10n.profileActionNotifications,
                systemImage: "bell.fill",
                badgeCount: container.unreadNotifications
            ) { route = .notifications }
            EKActionTile(
                title: L10n.profileActionMessages,
                systemImage: "envelope.fill",
                badgeCount: container.unreadMessages
            ) { route = .messages }
            EKActionTile(title: L10n.profileActionStats, systemImage: "chart.bar.fill") { route = .stats }
        }
    }

    @ViewBuilder private var audioProfileSection: some View {
        if let repository = container.audioRepository, let controller = container.audioPlayback {
            AudioProfileSectionView(repository: repository, controller: controller, account: container.audioAccount, onComments: { route = .audioComments },
                onBook: { container.open(route: .audiobook($0)) },
                onBrowse: { container.open(route: .audiobooks) },
                onLibrary: { container.open(route: .audioLibrary(tab: "saved")) },
                onTab: { container.open(route: .audioLibrary(tab: $0.rawValue)) })
        }
    }

    private var accountActions: some View {
        VStack(spacing: 10) {
            EKActionTile(title: L10n.accountSecurityTitle, systemImage: "lock.shield.fill") { route = .security }
            EKActionTile(title: L10n.communityBlockedUsers, systemImage: "hand.raised") { route = .blockedMembers }
                .accessibilityIdentifier("profile-blocked-members")
            EKActionTile(title: L10n.settingsTitle, systemImage: "gearshape.fill") { route = .settings }

            accountExitActions
        }
    }

    @ViewBuilder private var accountExitActions: some View {
        VStack(spacing: 10) {
            Button {
                Task { await container.logout() }
            } label: {
                Text(L10n.profileLogout)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 14)
                    .background(EKitapligimPalette.profileTealDeep)
                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            }
            .buttonStyle(.plain)

            // The server requires the current password for password accounts; the dedicated
            // screen collects it with an explicit confirmation instead of sending an empty request.
            Button {
                route = .deleteAccount
            } label: {
                Text(L10n.profileDeleteRequest)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(EKitapligimPalette.danger)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("profile.deleteAccount")
        }
        .padding(.top, 4)
    }

    // MARK: Diğer sekmeler

    private var librarySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            ProfileSectionHeading(title: L10n.profileLibrarySectionTitle, subtitle: L10n.profileLibrarySectionSubtitle)

            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12), count: dynamicTypeSize.isAccessibilitySize ? 1 : 2), spacing: 12) {
                LibraryShelfCard(title: L10n.profileStatReading, count: container.currentlyReading.count, systemImage: "book.pages.fill") {
                    route = .library(.reading)
                }
                LibraryShelfCard(title: L10n.profileStatRead, count: container.finishedBooks.count, systemImage: "checkmark.seal.fill") {
                    route = .library(.finished)
                }
                LibraryShelfCard(title: L10n.profileReadingList, count: container.wantToRead.count, systemImage: "bookmark.fill") {
                    route = .library(.wantToRead)
                }
                LibraryShelfCard(title: L10n.libraryTabFavorites, count: container.favoriteBooks.count, systemImage: "heart.fill") {
                    route = .library(.favorites)
                }
            }

            if container.libraryItems.isEmpty {
                ProfileEmptyState(message: L10n.profileLibraryEmpty)
            } else {
                ProfileSectionHeading(title: L10n.profileMyBooks, subtitle: nil)
                ForEach(container.libraryItems.prefix(6), id: \.bookId) { item in
                    NavigationLink { BookDetailDestination(bookIDString: item.bookId) } label: {
                        ProfileBookRow(item: item)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var postsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            ProfileSectionHeading(title: L10n.profileTabPosts, subtitle: L10n.profilePostsSubtitle)
            if isLoadingPosts && posts.isEmpty {
                EKSkeletonCard(height: 90)
                EKSkeletonCard(height: 90)
            } else if postsFailed && posts.isEmpty {
                EKInlineError(message: L10n.profileLoadFailed, retryTitle: L10n.commonRetry) {
                    Task { await loadPostsIfNeeded() }
                }
            } else if posts.isEmpty {
                ProfileEmptyState(message: L10n.profilePostsEmpty)
            } else {
                ForEach(posts) { post in
                    ProfilePostRow(post: post)
                }
            }
        }
        .task { await loadPostsIfNeeded() }
    }

    private var activitySection: some View {
        VStack(alignment: .leading, spacing: 12) {
            ProfileSectionHeading(title: L10n.profileTabActivity, subtitle: L10n.profileTabActivitySubtitle)
            ProfileActivityList(userID: profile?.id)
        }
    }

    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            ProfileSectionHeading(title: L10n.profileAboutStoryTitle, subtitle: L10n.profileTabAboutSubtitle)
            let about = EKitapligimFormat.plainText(profile?.about ?? "")
            if about.isEmpty {
                ProfileEmptyState(message: L10n.profileAboutEmpty)
            } else {
                Text(about)
                    .font(.subheadline)
                    .foregroundStyle(EKitapligimPalette.profileInk)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(16)
                    .ekitapligimCard()
            }
            ProfileInfoCard(profile: profile)
            Button(L10n.profileAboutEditAction) { route = .edit }
                .font(.subheadline.weight(.bold))
                .foregroundStyle(EKitapligimPalette.profileTealDeep)
        }
    }

    private var badgesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            ProfileSectionHeading(title: L10n.profileBadgesTitle, subtitle: L10n.profileTabBadgesSubtitle)
            let badges = profile?.badges ?? []
            if badges.isEmpty {
                ProfileEmptyState(message: L10n.profileBadgesEmpty)
            } else {
                ForEach(badges) { badge in
                    ProfileBadgeRow(badge: badge)
                }
            }
        }
    }

    // MARK: Veri

    /// Falls back to the stats embedded in the profile payload when `me/reading-stats` is not deployed.
    private var effectiveStats: ReadingStatsDTO {
        stats ?? profile?.readingStats ?? ReadingStatsDTO()
    }

    private func initialLoad() async {
        guard container.isSignedIn, container.profileState == nil else { return }
        await refresh()
    }

    private func refreshLibraryIfNeeded() async {
        let revision = container.sessionRevision
        guard container.isSignedIn, !Task.isCancelled, libraryRefreshSession != revision else { return }
        libraryRefreshSession = revision
        defer { if libraryRefreshSession == revision { libraryRefreshSession = nil } }
        await container.refreshLibrary()
    }

    private func refresh() async {
        guard container.isSignedIn else { return }
        errorMessage = nil
        container.readerShop.invalidate()
        async let shop = container.readerShop.refresh()
        await container.refreshSessionData()
        _ = await shop
        if container.profileState == nil {
            errorMessage = L10n.profileLoadFailed
        }
    }

    private func loadPostsIfNeeded() async {
        guard container.isSignedIn, posts.isEmpty, !isLoadingPosts else { return }
        let session = container.sessionRevision
        isLoadingPosts = true
        postsFailed = false
        defer { if session == container.sessionRevision { isLoadingPosts = false } }
        do {
            let loaded = try await container.profile.comments(page: 1).comments
            guard session == container.sessionRevision, !Task.isCancelled else { return }
            posts = loaded
        } catch {
            guard session == container.sessionRevision, !Task.isCancelled else { return }
            postsFailed = true
        }
    }
}

// MARK: - Bölümler

enum ProfileSection: String, CaseIterable, Identifiable {
    case profile, library, posts, activity, about, badges, audio

    var icon: String {
        switch self {
        case .profile: "person"
        case .library: "book"
        case .posts: "newspaper"
        case .activity: "clock.arrow.circlepath"
        case .about: "info.circle"
        case .badges: "rosette"
        case .audio: "headphones"
        }
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .profile: L10n.profileTabProfile
        case .library: L10n.profileTabLibrary
        case .posts: L10n.profileTabPosts
        case .activity: L10n.profileTabActivity
        case .about: L10n.profileTabAbout
        case .badges: L10n.profileTabBadges
        case .audio: AccountL10n.text("tab.audio")
        }
    }
}

private enum ProfileRoute: Hashable, Identifiable {
    case edit
    case stats
    case library(LibraryTab)
    case downloads
    case requests
    case comments
    case audioComments
    case notifications
    case messages
    case premium
    case settings
    case security
    case blockedMembers
    case deleteAccount

    var id: String { String(describing: self) }
}

// MARK: - Hero

private struct ProfileHero<Actions: View>: View {
    @Environment(\.winter) private var winter
    let profile: ProfileDTO?
    let subscription: SubscriptionDTO?
    let edit: () -> Void
    let logout: () -> Void
    @ViewBuilder let actions: () -> Actions
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var username: String { profile?.username ?? "" }
    private var isVerified: Bool { profile?.role?.showVerifiedBadge ?? false }
    private var isAdmin: Bool { profile?.isAdmin ?? (subscription?.isAdminTier ?? false) }
    private var isPremium: Bool { subscription?.isPremium ?? (profile?.isPremium ?? false) }
    private var isVip: Bool { subscription?.isVipSupporter == true || profile?.isVipSupporter == true }

    var body: some View {
        if winter {
            WinterPortrait(username: username, avatar: profile?.avatarUrl, banner: profile?.bannerUrl,
                           admin: isAdmin, vip: isVip, premium: isPremium, verified: isVerified, staff: profile?.isStaff == true, userID: profile?.id,
                           edit: profile?.canEdit == false ? nil : edit, logout: logout) {
                if hasDates { dates }
                actions()
            }
        } else if isVip {
            VipProfileHero(
                displayName: username,
                avatarUrl: profile?.avatarUrl,
                bannerUrl: profile?.bannerUrl,
                detail: EKitapligimFormat.date(profile?.registerDate ?? 0).map { L10n.profileJoinedOn($0) }
            )
        } else {
            standardHero
        }
    }

    private var standardPhoto: some View {
        ReaderAvatar(userID: profile?.id, urlString: profile?.avatarUrl, username: username, size: 90) { usualPhoto }
    }

    private var standardHero: some View {
        VStack(alignment: .leading, spacing: 0) {
            banner
            VStack(alignment: .leading, spacing: 14) {
                identity

                if hasDates {
                    Rectangle()
                        .fill(.white.opacity(0.12))
                        .frame(height: 1)
                        .accessibilityHidden(true)
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .top, spacing: 16) { dates }
                        VStack(alignment: .leading, spacing: 8) { dates }
                    }
                }
            }
            .padding(18)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(EKitapligimPalette.profileHeroGradient)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(.white.opacity(0.16))
        }
        .shadow(color: EKitapligimPalette.profileTealDeep.opacity(0.12), radius: 14, y: 6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("profile.hero")
    }

    private var banner: some View {
        // Artwork decorates the measured card; its intrinsic width must never size the profile.
        EKitapligimPalette.profileBannerGradient
            .frame(height: 96)
            .overlay {
                GeometryReader { geometry in
                    ZStack {
                        ProfileBannerArtwork(image: Image("home_library_scene"))
                            .opacity(0.5)
                        if let bannerUrl = profile?.bannerUrl,
                           !bannerUrl.isEmpty,
                           let url = URL(string: bannerUrl),
                           url.scheme?.lowercased() == "https" {
                            AsyncImage(url: url) { phase in
                                if case .success(let image) = phase {
                                    ProfileBannerArtwork(image: image)
                                }
                            }
                        }
                        ShopCover(userID: profile?.id)
                    }
                    .frame(width: geometry.size.width, height: geometry.size.height)
                    .clipped()
                }
            }
            .overlay {
                LinearGradient(colors: [.clear, Color(hex: 0x0D3B42).opacity(0.72)],
                               startPoint: .center, endPoint: .bottom)
            }
            .clipped()
            .accessibilityHidden(true)
    }

    private var identity: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 14))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
        return layout {
            standardPhoto

            VStack(alignment: .leading, spacing: 6) {
                ReaderName(userID: profile?.id, name: username, dark: true) {
                    PremiumMemberName(username: username,
                        isPremium: isPremium, isVerified: isVerified,
                        badgeColor: EKitapligimPalette.profileGold,
                        visualPrefix: isPremium ? MembershipTier.premium.namePrefix : "")
                }
                        .font(.title2.weight(.bold))
                        .foregroundStyle(.white)
                        .lineLimit(isPremium || dynamicTypeSize.isAccessibilitySize ? nil : 2)
                        .fixedSize(horizontal: false, vertical: true)
                        .layoutPriority(1)
                        .accessibilityIdentifier("profile.username")
                Text(profile?.displayTitle ?? L10n.profileMemberFallback)
                    .font(.caption)
                    .foregroundStyle(.white.opacity(0.82))
                    .fixedSize(horizontal: false, vertical: true)
                if isAdmin || isPremium {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 7) { roleBadges }
                        VStack(alignment: .leading, spacing: 6) { roleBadges }
                    }
                    .padding(.top, 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    @ViewBuilder private var usualPhoto: some View {
        if isPremium {
            PremiumAvatarFrame(size: 94) { diameter in
                EKAvatar(urlString: profile?.avatarUrl, username: username, size: diameter,
                    background: Color(hex: 0xEAF3EF), foreground: EKitapligimPalette.profileTeal)
            }
        } else {
            EKAvatar(urlString: profile?.avatarUrl, username: username, size: 76,
                background: .white.opacity(0.16), foreground: .white)
                .padding(4)
                .background(.white.opacity(0.12), in: Circle())
                .overlay { Circle().strokeBorder(.white.opacity(0.65), lineWidth: 1.5) }
                .shadow(color: .black.opacity(0.16), radius: 8, y: 4)
        }
    }

    @ViewBuilder private var roleBadges: some View {
        if isAdmin { heroChip(L10n.profileRoleAdmin, systemImage: "shield.fill") }
        if isPremium { PremiumMemberPill() }
    }

    private var hasDates: Bool {
        EKitapligimFormat.date(profile?.registerDate ?? 0) != nil
            || EKitapligimFormat.date(profile?.lastActivity ?? 0) != nil
    }

    @ViewBuilder private var dates: some View {
        if let joined = EKitapligimFormat.date(profile?.registerDate ?? 0) {
            heroFootnote(L10n.profileJoinedOn(joined), systemImage: "calendar")
        }
        if profile?.activityVisible != false, let seen = EKitapligimFormat.date(profile?.lastActivity ?? 0) {
            heroFootnote(L10n.profileLastSeen(seen), systemImage: "clock")
        }
    }

    private func heroChip(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage).accessibilityHidden(true)
            Text(title).fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption2.weight(.bold))
        .foregroundStyle(EKitapligimPalette.profileGold)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(.white.opacity(0.13), in: Capsule())
        .overlay { Capsule().stroke(EKitapligimPalette.profileGold.opacity(0.5)) }
    }

    private func heroFootnote(_ text: String, systemImage: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 5) {
            Image(systemName: systemImage).accessibilityHidden(true)
            Text(text).fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption2)
        .foregroundStyle(.white.opacity(0.75))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - İstatistik şeridi

private struct ProfileStatsBand: View {
    @Environment(\.winter) private var winter
    @ScaledMetric private var scale: CGFloat = 1
    @State private var width: CGFloat = 360
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let profile: ProfileDTO?
    let readingCount: Int
    let finishedCount: Int
    let listedCount: Int
    let onShelfTap: (LibraryTab) -> Void

    private var columnCount: Int {
        if winter { return width / scale >= 306 ? 3 : width / scale >= 166 ? 2 : 1 }
        if dynamicTypeSize >= .accessibility3 { return 1 }
        return dynamicTypeSize.isAccessibilitySize ? 2 : 3
    }

    var body: some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: 8, alignment: .top),
                           count: columnCount),
            alignment: .center,
            spacing: 8
        ) {
            statCell(value: profile?.messageCount ?? 0, label: L10n.profileStatMessages)
            statCell(value: profile?.reactionScore ?? 0, label: L10n.profileStatReactions)
            statCell(value: profile?.trophyPoints ?? 0, label: L10n.profileStatPoints)
            shelfCell(value: readingCount, label: L10n.profileStatReading, tab: .reading)
            shelfCell(value: finishedCount, label: L10n.profileStatRead, tab: .finished)
            shelfCell(value: listedCount, label: L10n.profileStatListed, tab: .wantToRead)
        }
        .padding(10)
        .frame(maxWidth: .infinity)
        .background(.white, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .strokeBorder(EKitapligimPalette.profileBorder)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("profile.stats")
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private func shelfCell(value: Int, label: String, tab: LibraryTab) -> some View {
        Button { onShelfTap(tab) } label: {
            statCell(value: value, label: label, isShelf: true)
        }
        .accessibilityLabel(label)
        .accessibilityValue(EKitapligimFormat.count(value))
        .buttonStyle(.plain)
    }

    @ViewBuilder private func statCell(value: Int, label: String, isShelf: Bool = false) -> some View {
        if winter {
            let labels = [L10n.profileStatMessages, L10n.profileStatReactions, L10n.profileStatPoints,
                          L10n.profileStatReading, L10n.profileStatRead, L10n.profileStatListed]
            let symbols = ["bubble.left.and.bubble.right", "rosette", "star", "book", "checkmark.circle", "bookmark"]
            let index = labels.firstIndex(of: label) ?? 0
            let compact = width / scale / CGFloat(columnCount) < 117
            let layout = compact ? AnyLayout(VStackLayout(spacing: 4)) : AnyLayout(HStackLayout(spacing: 6))
            layout {
                Image(systemName: symbols[index]).foregroundStyle(index % 3 == 2 ? Color(hex: 0x985506) : Winter.pine)
                VStack(alignment: compact ? .center : .leading, spacing: 2) {
                    Text(EKitapligimFormat.count(value)).font(Winter.title(17).bold()).foregroundStyle(Winter.ink)
                    Text(label).font(Winter.sans(11)).foregroundStyle(Color(hex: 0x4E6378))
                        .fixedSize(horizontal: false, vertical: true)
                }
            }.frame(maxWidth: .infinity, minHeight: 48).accessibilityElement(children: .combine)
        } else { classicStat(value: value, label: label, isShelf: isShelf) }
    }

    private func classicStat(value: Int, label: String, isShelf: Bool) -> some View {
        VStack(spacing: 5) {
            Text(EKitapligimFormat.count(value))
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundStyle(isShelf ? EKitapligimPalette.profileTealDeep : EKitapligimPalette.profileInk)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.65)
            Text(label)
                .font(.caption2)
                .foregroundStyle(EKitapligimPalette.profileMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 68, alignment: .top)
        .background(isShelf ? EKitapligimPalette.profileTealSoft : Color.clear,
                    in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        .contentShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Okuma özeti ve hedef

private struct ReadingSummaryStrip: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let readingCount: Int
    let finishedCount: Int
    let listedCount: Int

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 14))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 0))
        layout {
            cell(value: readingCount, label: L10n.profileSummaryReading)
            if !dynamicTypeSize.isAccessibilitySize { divider }
            cell(value: finishedCount, label: L10n.profileSummaryRead)
            if !dynamicTypeSize.isAccessibilitySize { divider }
            cell(value: listedCount, label: L10n.profileSummaryListed)
        }
        .padding(.vertical, 15)
        .frame(maxWidth: .infinity)
        .background(EKitapligimPalette.profileTealSoft)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private func cell(value: Int, label: String) -> some View {
        VStack(spacing: 3) {
            Text(EKitapligimFormat.count(value))
                .font(.title3.weight(.heavy))
                .foregroundStyle(EKitapligimPalette.profileTealDeep)
            Text(label)
                .font(.caption2)
                .foregroundStyle(EKitapligimPalette.profileMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    private var divider: some View {
        Rectangle()
            .fill(EKitapligimPalette.profileBorder)
            .frame(width: 1, height: 30)
    }
}

private struct ReadingAchievementCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let stats: ReadingStatsDTO
    let onOpenStats: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            let headerLayout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
                : AnyLayout(HStackLayout(alignment: .center, spacing: 14))
            headerLayout {
                EKProgressRing(progress: Double(stats.goalProgressPercent) / 100)

                VStack(alignment: .leading, spacing: 4) {
                    Text(stats.goalCompleted ? L10n.readingGoalCompletedTitle : L10n.readingGoalTitle)
                        .font(.subheadline.weight(.heavy))
                        .foregroundStyle(EKitapligimPalette.profileInk)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(EKitapligimPalette.profileMuted)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)

                EKPill(
                    title: stats.goalCompleted ? L10n.readingGoalDonePill : L10n.readingGoalTodayPill,
                    foreground: stats.goalCompleted ? EKitapligimPalette.successInk : EKitapligimPalette.profileTealDeep,
                    background: stats.goalCompleted ? EKitapligimPalette.successSoft : EKitapligimPalette.profileTealSoft
                )
            }

            let metricLayout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(spacing: 14))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
            metricLayout {
                metric(L10n.readingGoalTotalPages, value: L10n.readingGoalPageCount(stats.totalPages))
                metric(L10n.readingGoalDuration, value: EKitapligimFormat.readingMinutes(stats.totalMinutes))
                metric(L10n.readingGoalStreak, value: L10n.readingGoalDayCount(stats.streakCount))
            }

            Button(L10n.profileActionStats, action: onOpenStats)
                .font(.caption.weight(.bold))
                .foregroundStyle(EKitapligimPalette.profileTealDeep)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ekitapligimCard()
    }

    private var subtitle: String {
        stats.goalCompleted
            ? L10n.readingGoalCompletedSubtitle
            : L10n.readingGoalSubtitle(
                done: stats.todayMinutes,
                goal: stats.dailyGoalMinutes,
                remaining: stats.remainingMinutes
            )
    }

    private func metric(_ label: String, value: String) -> some View {
        VStack(spacing: 3) {
            Text(value)
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(EKitapligimPalette.profileInk)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Text(label)
                .font(.caption2)
                .foregroundStyle(EKitapligimPalette.profileMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Günlük kotalar

private struct DailyLimitSection: View {
    @Environment(\.winter) private var winter
    let subscription: SubscriptionDTO?
    let isAdmin: Bool

    var body: some View {
        VStack(spacing: 10) {
            quotaCard(
                quota: subscription?.dailyRead,
                title: isAdmin ? L10n.quotaAdminTitle : L10n.quotaReadTitle,
                adminDetail: L10n.quotaAdminRead,
                systemImage: "book.fill",
                gradient: isAdmin ? EKitapligimPalette.quotaAdminGradient : EKitapligimPalette.quotaReadGradient,
                isRead: true
            )
            quotaCard(
                quota: subscription?.dailyDownload,
                title: isAdmin ? L10n.quotaAdminTitle : L10n.quotaDownloadTitle,
                adminDetail: L10n.quotaAdminDownload,
                systemImage: "arrow.down.circle.fill",
                gradient: isAdmin ? EKitapligimPalette.quotaAdminGradient : EKitapligimPalette.quotaDownloadGradient,
                isRead: false
            )
        }
    }

    @ViewBuilder private func quotaCard(
        quota: DailyQuotaDTO?,
        title: String,
        adminDetail: String,
        systemImage: String,
        gradient: LinearGradient,
        isRead: Bool
    ) -> some View {
        let used = quota?.used ?? 0
        let limit = quota?.limit ?? 0
        let isUnlimited = isAdmin || (quota?.isUnlimited ?? false)
        let subtitle = isUnlimited
            ? L10n.quotaAdminSubtitle(used: used, detail: adminDetail)
            : (isRead ? L10n.quotaReadSubtitle(used: used, limit: limit) : L10n.quotaDownloadSubtitle(used: used, limit: limit))
        let progress: Double = {
            if isUnlimited { return 0 }
            if limit <= 0 { return 1 }
            return min(max(Double(used) / Double(limit), 0), 1)
        }()

        if winter, quota != nil {
            let tier = isAdmin ? WinterL10n.text("portrait.admin") : subscription?.isPremium == true ? WinterL10n.text("coverTitle") : ""
            let remaining = quota?.remaining ?? 0
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 9) {
                    Text(WinterL10n.text(isRead ? "portrait.read" : "portrait.download") + (tier.isEmpty ? "" : "  ◆  " + tier))
                        .font(Winter.sans(12, bold: true)).foregroundStyle(Winter.gold)
                    Text(isUnlimited ? WinterL10n.text(isRead ? "portrait.readUnlimited" : "portrait.downloadUnlimited")
                         : remaining <= 0 ? WinterL10n.text("portrait.none") : WinterL10n.count("portrait.left", remaining))
                        .font(Winter.title(18))
                    if !isUnlimited && limit > 0 { ProgressView(value: progress).tint(Winter.gold) }
                    Text(subtitle).font(Winter.sans(12))
                }.frame(maxWidth: .infinity, alignment: .leading)
                WinterSprite(name: "ny_kitaplar", index: isRead ? 1 : 0, columns: 2, rows: 1)
                    .frame(width: 86, height: 86).blendMode(.screen)
            }.foregroundStyle(Winter.cream).padding(16)
                .background(LinearGradient(colors: [isRead ? Winter.pine : Color(hex: 0x123860), Winter.night],
                                           startPoint: .leading, endPoint: .trailing))
                .compositingGroup().clipShape(RoundedRectangle(cornerRadius: 18))
                .overlay { RoundedRectangle(cornerRadius: 18).strokeBorder(Winter.edge) }
        } else {
        EKQuotaCard(
            title: title,
            subtitle: subtitle,
            systemImage: systemImage,
            trailingValue: isUnlimited ? (isAdmin ? L10n.quotaAdminValue : L10n.quotaUnlimitedValue) : String(quota?.remaining ?? 0),
            trailingCaption: isUnlimited ? L10n.quotaActiveCaption : L10n.quotaRemainingCaption,
            progress: progress,
            gradient: gradient,
            isUnlimited: isUnlimited
        )
        }
    }
}

// MARK: - Okumaya devam et

private struct ContinueReadingCard: View {
    let item: LibraryItemDTO?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L10n.continueReadingEyebrow)
                .font(.system(size: 10, weight: .heavy))
                .tracking(0.9)
                .foregroundStyle(EKitapligimPalette.profileTealDeep)

            if let item {
                NavigationLink { BookDetailDestination(bookIDString: item.bookId) } label: {
                    HStack(spacing: 13) {
                        EKitapligimRemoteCover(urlString: item.coverUrl, title: item.title, author: item.author)
                            .frame(width: 56, height: 82)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        VStack(alignment: .leading, spacing: 5) {
                            Text(item.title.isEmpty ? L10n.commonBookNumber(item.bookId) : item.title)
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(EKitapligimPalette.profileInk)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            if !item.author.isEmpty {
                                Text(item.author)
                                    .font(.caption)
                                    .foregroundStyle(EKitapligimPalette.profileMuted)
                                    .multilineTextAlignment(.leading)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Text(item.positionType == "epub" ? L10n.commonPercent(item.displayProgressPercent) : L10n.continueReadingFromPage(max(item.lastReadPage, 1)))
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(EKitapligimPalette.profileTealDeep)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                            ProgressView(value: Double(item.displayProgressPercent), total: 100)
                                .tint(EKitapligimPalette.profileSuccess)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .layoutPriority(1)
                        Image(systemName: "chevron.right")
                            .font(.caption)
                            .foregroundStyle(EKitapligimPalette.profileTeal)
                    }
                }
                .buttonStyle(.plain)
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L10n.continueReadingEmptyTitle)
                        .font(.subheadline.weight(.bold))
                        .foregroundStyle(EKitapligimPalette.profileInk)
                    Text(L10n.continueReadingEmptySubtitle)
                        .font(.caption)
                        .foregroundStyle(EKitapligimPalette.profileMuted)
                }
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ekitapligimCard()
    }
}

// MARK: - Premium kart

private struct PremiumMembershipCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let subscription: SubscriptionDTO?
    let isPremium: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 11) {
                let headerLayout = dynamicTypeSize.isAccessibilitySize
                    ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                    : AnyLayout(HStackLayout(alignment: .center, spacing: 10))
                headerLayout {
                    Image(systemName: "crown.fill")
                        .font(.headline)
                        .foregroundStyle(EKitapligimPalette.profileGold)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(isPremium ? L10n.premiumCardActiveTitle : L10n.premiumCardUpgradeTitle)
                            .font(.subheadline.weight(.heavy))
                            .foregroundStyle(.white)
                        Text(detail)
                            .font(.caption)
                            .foregroundStyle(.white.opacity(0.85))
                            .fixedSize(horizontal: false, vertical: true)
                            .multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                    Text(isPremium ? L10n.premiumCardActiveBadge : L10n.premiumCardBadge)
                        .font(.system(size: 9, weight: .heavy))
                        .foregroundStyle(EKitapligimPalette.profileGoldDeep)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(EKitapligimPalette.profileGold, in: Capsule())
                }

                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 8) { benefits }
                        .fixedSize(horizontal: true, vertical: false)
                    VStack(alignment: .leading, spacing: 8) { benefits }
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(EKitapligimPalette.quotaPremiumGradient)
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private var detail: String {
        guard isPremium else { return L10n.premiumCardUpgradeSubtitle }
        if let days = subscription?.remainingDays, days > 0 {
            return L10n.premiumCardRemainingDays(days)
        }
        return L10n.premiumCardActiveNote
    }

    @ViewBuilder private var benefits: some View {
        benefitPill(L10n.premiumCardReadPerk, systemImage: "book.fill")
        benefitPill(L10n.premiumCardDownloadPerk, systemImage: "arrow.down.circle.fill")
        Text(L10n.premiumCardDiscover)
            .font(.caption2.weight(.bold))
            .foregroundStyle(.white)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func benefitPill(_ title: String, systemImage: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: systemImage).font(.system(size: 9, weight: .bold))
            Text(title).font(.caption2.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(.white.opacity(0.16), in: Capsule())
    }
}

// MARK: - Metrikler ve üyelik bilgileri

private struct ProfileMetricsRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let profile: ProfileDTO?

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: 10))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
        layout {
            metric(L10n.profileMetricComments, value: profile?.messageCount ?? 0, systemImage: "text.bubble.fill")
            metric(L10n.profileMetricReactions, value: profile?.reactionScore ?? 0, systemImage: "hand.thumbsup.fill")
            metric(L10n.profileMetricPoints, value: profile?.trophyPoints ?? 0, systemImage: "star.fill")
        }
    }

    private func metric(_ label: String, value: Int, systemImage: String) -> some View {
        VStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(.caption)
                .foregroundStyle(EKitapligimPalette.profileTeal)
            Text(EKitapligimFormat.count(value))
                .font(.subheadline.weight(.heavy))
                .foregroundStyle(EKitapligimPalette.profileInk)
            Text(label)
                .font(.caption2)
                .foregroundStyle(EKitapligimPalette.profileMuted)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 13)
        .ekitapligimCard(radius: 14)
        .accessibilityElement(children: .combine)
    }
}

private struct ProfileInfoCard: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let profile: ProfileDTO?

    private var profileOnlineStatusValue: String {
        // This row describes the saved visibility preference, not live session presence.
        // Match ProfileEditView's default when older profile responses omit the setting.
        (profile?.activityVisible ?? true) ? L10n.profileInfoVisible : L10n.profileInfoHidden
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 11) {
            let headerLayout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 10))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
            headerLayout {
                VStack(alignment: .leading, spacing: 3) {
                    Text(L10n.profileInfoTitle)
                        .font(.subheadline.weight(.heavy))
                        .foregroundStyle(EKitapligimPalette.profileInk)
                    Text(L10n.profileInfoSubtitle)
                        .font(.caption)
                        .foregroundStyle(EKitapligimPalette.profileMuted)
                }
                Spacer(minLength: 0)
                EKPill(
                    title: L10n.profileInfoActiveBadge,
                    foreground: EKitapligimPalette.successInk,
                    background: EKitapligimPalette.successSoft
                )
            }

            let about = EKitapligimFormat.plainText(profile?.about ?? "")
            if !about.isEmpty {
                EKInfoRow(label: L10n.profileInfoAbout, value: about, systemImage: "person.text.rectangle")
            }
            if let location = profile?.location, !location.isEmpty {
                EKInfoRow(label: L10n.profileInfoLocation, value: location, systemImage: "mappin.and.ellipse")
            }
            if let website = profile?.website, !website.isEmpty {
                EKInfoRow(label: L10n.profileInfoWebsite, value: website, systemImage: "link")
            }
            if let joined = EKitapligimFormat.date(profile?.registerDate ?? 0) {
                EKInfoRow(label: L10n.profileInfoRegisterDate, value: joined, systemImage: "calendar")
            }
            if let seen = EKitapligimFormat.date(profile?.lastActivity ?? 0) {
                EKInfoRow(label: L10n.profileInfoLastActivity, value: seen, systemImage: "clock")
            }
            EKInfoRow(
                label: L10n.profileInfoOnlineStatus,
                value: profileOnlineStatusValue,
                systemImage: "circle.fill"
            )
            EKInfoRow(
                label: L10n.profileMemberGroup,
                value: profile?.role?.roleLabel.isEmpty == false ? (profile?.role?.roleLabel ?? "") : L10n.profileMemberFallbackGroup,
                systemImage: "person.2"
            )
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ekitapligimCard()
    }
}

// MARK: - Gönderi satırı

private struct ProfilePostRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let post: ForumPostDTO

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            let headerLayout = dynamicTypeSize.isAccessibilitySize
                ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
                : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
            headerLayout {
                EKPill(title: L10n.profilePostBadge)
                Text(post.threadTitle ?? L10n.profileForumPost)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(EKitapligimPalette.profileInk)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Text(EKitapligimFormat.relativeTime(post.postDate))
                    .font(.caption2)
                    .foregroundStyle(EKitapligimPalette.profileMuted)
            }
            Text(EKitapligimFormat.plainText(post.message))
                .font(.subheadline)
                .foregroundStyle(EKitapligimPalette.profileInk)
                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 4)
                .fixedSize(horizontal: false, vertical: true)
                .multilineTextAlignment(.leading)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ekitapligimCard(radius: 15)
    }
}

private struct ProfileBadgeRow: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let badge: ProfileBadgeDTO

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 12))
        layout {
            Image(systemName: "rosette")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(EKitapligimPalette.amber)
                .frame(width: 42, height: 42)
                .background(EKitapligimPalette.amberSoft)
                .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(badge.title)
                    .font(.subheadline.weight(.bold))
                    .foregroundStyle(EKitapligimPalette.profileInk)
                Text(badge.description.isEmpty ? L10n.profileBadgeEarnedMessage : badge.description)
                    .font(.caption)
                    .foregroundStyle(EKitapligimPalette.profileMuted)
                    .fixedSize(horizontal: false, vertical: true)
                    .multilineTextAlignment(.leading)
                if let date = EKitapligimFormat.date(badge.awardDate) {
                    Text(L10n.profileBadgeEarnedOn(date))
                        .font(.caption2)
                        .foregroundStyle(EKitapligimPalette.profileMuted)
                }
            }
            Spacer(minLength: 0)
            if badge.points > 0 {
                Text("+\(badge.points)")
                    .font(.caption.weight(.heavy))
                    .foregroundStyle(EKitapligimPalette.profileGoldDeep)
            }
        }
        .padding(13)
        .frame(maxWidth: .infinity, alignment: .leading)
        .ekitapligimCard(radius: 15)
        .accessibilityElement(children: .combine)
    }
}
