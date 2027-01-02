import SwiftUI
import EkitapligimCore

/// Canlı Aktivite — cursor paginated activity stream with the CANLI badge.
@MainActor
struct LiveActivityView: View {
    @EnvironmentObject private var container: AppContainer
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.winter) private var winter
    @State private var group = ActivityFeedGroup.all
    @State private var query = ""
    @State private var discover = false
    @State private var pendingRoute: AppRoute?
    var userID: String?

    private var visible: [LiveActivityItemDTO] {
        winter ? model.items.filter { group.matches($0, query: query) } : model.items
    }

    private struct Filter: Hashable {
        let group: ActivityFeedGroup
        let query: String
        let first: String?
    }

    @StateObject private var model = LiveActivityModel()

    private struct Lifecycle: Hashable {
        let isActive: Bool
        let sessionID: UUID
        let userID: String?
    }

    private var lifecycle: Lifecycle {
        Lifecycle(isActive: scenePhase == .active, sessionID: container.sessionRevision, userID: userID)
    }

    var body: some View {
        ZStack {
            if winter { Winter.paper.ignoresSafeArea() } else { EKitapligimPageBackground() }
            ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    if winter {
                        WinterFeedHeader(items: model.items, group: $group, query: $query,
                            discover: { discover = true }, refresh: { Task { await model.load(reset: true) } })
                    } else {
                    CommunityLiteraryHero(
                        artwork: "community_reader_salon",
                        artworkBehindCopy: true,
                        eyebrow: CommunityRefreshL10n.text("activity.eyebrow"),
                        title: CommunityRefreshL10n.text("activity.title"),
                        emphasis: CommunityRefreshL10n.text("activity.emphasis"),
                        subtitle: CommunityRefreshL10n.text("activity.body"),
                        actionTitle: CommunityRefreshL10n.text("activity.discover")
                    ) { withAnimation { proxy.scrollTo("activity-feed", anchor: .top) } }
                    ModernSectionHeading(title: CommunityRefreshL10n.text("activity.collection"))
                        .id("activity-feed")
                    }
                    content
                }
                .padding(.horizontal, winter ? 12 : 18)
                .padding(.vertical, 12)
                .floatingLauncherClearance()
            }
            .refreshable { await model.load(reset: true) }
            .accessibilityIdentifier("live.scroll")
            }
        }
        .navigationTitle(winter ? WinterL10n.text("flow") : L10n.liveActivityTitle)
        .sheet(isPresented: $discover, onDismiss: {
            if let pendingRoute { container.open(route: pendingRoute); self.pendingRoute = nil }
        }) {
            WinterFeedDiscovery(items: model.items, members: userID == nil ? model.recentPremiumMembers : []) { route in
                pendingRoute = route
                discover = false
            }
        }
        .task(id: Filter(group: group, query: query, first: model.items.first?.id)) {
            guard winter, group != .all || !query.isEmpty else { return }
            for _ in 0..<8 {
                do { try await Task.sleep(for: .milliseconds(query.isEmpty ? 180 : 500)) } catch { return }
                guard visible.count < 6, model.hasMore, !model.isLoading, !model.isLoadingMore,
                      model.errorMessage == nil else { return }
                await model.load(reset: false)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { Task { await model.load(reset: true) } } label: {
                    Image(systemName: "arrow.clockwise").frame(minWidth: 44, minHeight: 44)
                }.disabled(model.isLoading).accessibilityLabel(L10n.commonRefresh)
                    .accessibilityIdentifier("live.refresh")
            }
        }
        .task(id: lifecycle) {
            model.configure(repository: container.liveActivity, sessionID: container.sessionRevision, userID: userID)
            guard scenePhase == .active else { return }
            await model.load(reset: true)
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(20)) } catch { return }
                guard !Task.isCancelled else { return }
                await model.refreshLatest()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .audioActivityChanged)) { _ in
            guard scenePhase == .active else { return }
            Task { await model.refreshLatest() }
        }
        .onReceive(NotificationCenter.default.publisher(for: .libraryActivityChanged)) { _ in
            guard scenePhase == .active else { return }
            Task { await model.refreshLatest() }
        }
    }

    @ViewBuilder private var content: some View {
        if model.isLoading && model.items.isEmpty {
            EKSkeletonCard(height: 74)
            EKSkeletonCard(height: 74)
            EKSkeletonCard(height: 74)
        } else if let errorMessage = model.errorMessage, model.items.isEmpty {
            EKStateCard(
                title: L10n.liveActivityErrorTitle,
                message: errorMessage,
                retryTitle: L10n.commonRetry
            ) {
                Task { await model.load(reset: true) }
            }
        } else if model.items.isEmpty {
            EKStateCard(title: L10n.liveActivityEmptyTitle, message: L10n.liveActivityEmptySubtitle)
        } else {
            if !winter, userID == nil, !model.recentPremiumMembers.isEmpty {
                RecentPremiumMembersStrip(members: model.recentPremiumMembers)
            }
            let entries = visible
            if entries.isEmpty {
                EKStateCard(title: L10n.liveActivityEmptyTitle, message: L10n.liveActivityEmptySubtitle)
            }
            VStack(alignment: .leading, spacing: 0) {
                ForEach(Array(entries.enumerated()), id: \.element.id) { index, item in
                    LiveActivityRow(item: item, style: .timeline, showsConnector: index < entries.count - 1)
                }
            }
            if let errorMessage = model.errorMessage {
                EKInlineError(message: errorMessage)
            }
            if model.hasMore {
                EKLoadMoreButton(isLoading: model.isLoadingMore, tint: EKitapligimPalette.liveRed) {
                    Task { await model.load(reset: false) }
                }
            }
        }
    }

}

// MARK: - Aktivite satırı

enum LiveActivityRowStyle {
    case standard
    case compact
    case timeline
}

struct LiveActivityRow: View {
    @Environment(\.winter) private var winter
    @EnvironmentObject private var container: AppContainer
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    let item: LiveActivityItemDTO
    var style: LiveActivityRowStyle = .standard
    var showsChevron: Bool = true
    var showsConnector: Bool = false

    private var kind: LiveActivityKind { LiveActivityKind(rawValue: item.type) }

    var body: some View {
        Group {
            switch style {
            case .timeline:
                if winter { winterActivity }
                else { timelineRowContent }
            case .compact, .standard: rowContent
            }
        }.accessibilityElement(children: .contain)
    }

    private var winterActivity: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 8))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        return layout {
            if let actor = item.actor {
                Button { if let route = item.memberDestination { container.open(route: route) } } label: {
                    MembershipAvatar(tier: item.actorTier, urlString: actor.avatarUrl, username: actor.username, size: 40, userID: actor.id)
                        .overlay(alignment: .bottomTrailing) {
                            Image(systemName: kind.systemImage).font(.system(size: 12)).foregroundStyle(.white)
                                .frame(width: 18, height: 18).background(kind.tint, in: Circle())
                        }.frame(width: 44, height: 44)
                }.accessibilityLabel(actor.username).disabled(item.memberDestination == nil)
                    .accessibilityIdentifier("live.member." + item.id)
            }
            VStack(alignment: .leading, spacing: 5) {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 6) { winterActor }.fixedSize()
                    VStack(alignment: .leading, spacing: 4) { winterActor }
                }
                linkedMessage.font(Winter.sans(13)).foregroundStyle(Winter.ink)
                    .fixedSize(horizontal: false, vertical: true)
                if let book = item.book, !book.author.isEmpty {
                    Text(book.author).font(Winter.sans(12)).foregroundStyle(EKitapligimPalette.muted)
                }
            }.frame(maxWidth: .infinity, alignment: .leading)
            VStack(alignment: .trailing, spacing: 6) {
                Text(EKitapligimFormat.relativeTime(item.eventDate)).font(Winter.sans(10))
                    .foregroundStyle(EKitapligimPalette.muted).multilineTextAlignment(.trailing)
                if let book = item.book {
                    Button { if let route = item.bookDestination { container.open(route: route) } } label: {
                        EKitapligimRemoteCover(urlString: book.coverUrl ?? "", title: book.title, author: book.author, contentMode: .fit)
                            .frame(width: 41, height: 60).frame(width: 44)
                    }.disabled(item.bookDestination == nil).accessibilityLabel(book.title)
                        .accessibilityIdentifier("live.book." + item.id)
                }
            }.frame(maxWidth: dynamicTypeSize.isAccessibilitySize ? .infinity : 73, alignment: .trailing)
        }.buttonStyle(.plain).padding(.horizontal, 10).padding(.vertical, 12)
            .background(.white, in: RoundedRectangle(cornerRadius: 13)).padding(.bottom, 8)
    }

    @ViewBuilder private var winterActor: some View {
        if let actor = item.actor {
            Button { if let route = item.memberDestination { container.open(route: route) } } label: {
                ReaderName(userID: actor.id, name: actor.username) { Text(item.actorTier.namePrefix + actor.username) }
                    .font(Winter.sans(13, bold: true))
                    .foregroundStyle(Winter.ink).fixedSize(horizontal: false, vertical: true)
            }.disabled(item.memberDestination == nil)
        }
        Button(action: openActivity) {
            Text(kind.title).font(Winter.sans(11, bold: true)).foregroundStyle(kind.tint).padding(.horizontal, 6)
                .padding(.vertical, 3).background(kind.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: 7))
        }.disabled(!hasDestination).accessibilityLabel(EKitapligimFormat.plainText(item.message))
            .accessibilityIdentifier("live.activity." + item.id)
    }

    private var timelineRowContent: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                ZStack {
                    Circle()
                        .fill(kind.tint.opacity(0.16))
                        .frame(width: 34, height: 34)
                    Circle()
                        .fill(kind.tint)
                        .frame(width: 10, height: 10)
                }
                if showsConnector {
                    Rectangle()
                        .fill(kind.tint.opacity(0.22))
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                        .padding(.vertical, 4)
                }
            }
            .frame(width: 34)

            VStack(alignment: .leading, spacing: 8) {
                activityBody
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(EKitapligimPalette.paper)
            .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(EKitapligimPalette.border)
            }
            .shadow(color: EKitapligimPalette.ink.opacity(0.04), radius: 8, y: 3)
            .padding(.bottom, showsConnector ? 14 : 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var rowContent: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(kind.tint.opacity(0.14))
                Image(systemName: kind.systemImage)
                    .font(.caption)
                    .foregroundStyle(kind.tint)
            }
            .frame(width: 38, height: 38)

            activityBody

            if showsChevron, hasDestination {
                Image(systemName: "chevron.right")
                    .font(.caption2)
                    .foregroundStyle(EKitapligimPalette.muted)
            }
        }
        .padding(style == .compact ? EdgeInsets(top: 12, leading: 16, bottom: 12, trailing: 16) : EdgeInsets(top: 13, leading: 13, bottom: 13, trailing: 13))
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(style == .compact ? AnyShapeStyle(Color.clear) : AnyShapeStyle(EKitapligimPalette.paper))
        .clipShape(RoundedRectangle(cornerRadius: style == .compact ? 0 : 15, style: .continuous))
        .overlay {
            if style != .compact {
                RoundedRectangle(cornerRadius: 15, style: .continuous)
                    .stroke(EKitapligimPalette.border)
            }
        }
        .shadow(color: style == .compact ? .clear : EKitapligimPalette.ink.opacity(0.04), radius: 8, y: 3)
        .accessibilityElement(children: .contain)
    }

    private var activityBody: some View {
        VStack(alignment: .leading, spacing: 4) {
            (dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6)) : AnyLayout(HStackLayout(spacing: 6))) {
                Button(action: openActivity) {
                    Text(kind.title).font(.caption2.weight(.heavy)).foregroundStyle(kind.tint)
                        .padding(.horizontal, 9).padding(.vertical, 5)
                        .background(kind.tint.opacity(0.12), in: Capsule()).frame(minHeight: 44)
                }.buttonStyle(.plain).disabled(!hasDestination)
                    .accessibilityLabel(EKitapligimFormat.plainText(item.message))
                    .accessibilityIdentifier("live.activity.\(item.id)")
                Spacer(minLength: 0)
                Text(EKitapligimFormat.relativeTime(item.eventDate))
                    .font(.caption2)
                    .foregroundStyle(EKitapligimPalette.muted)
            }

            if let actor = item.actor, let route = item.memberDestination {
                Button { container.open(route: route) } label: {
                    HStack(spacing: 9) {
                        MembershipAvatar(tier: item.actorTier, urlString: actor.avatarUrl, username: actor.username,
                                         size: item.actorTier == .member ? 30 : 34, userID: actor.id)
                        ReaderName(userID: actor.id, name: actor.username) {
                            Text(item.actorTier.namePrefix + actor.username)
                                .foregroundStyle(item.actorTier == .vip ? VipStyle.ink : CommunityStyle.teal)
                        }.font(.subheadline.weight(.bold)).fixedSize(horizontal: false, vertical: true)
                    }.frame(minHeight: 44)
                }.buttonStyle(.plain).accessibilityIdentifier("live.member.\(item.id)")
                    .accessibilityHint(CommunityDesignL10n.text("activity.member"))
            }
            linkedMessage
                .font(style == .compact ? .caption : .subheadline)
                .foregroundStyle(EKitapligimPalette.ink)
                .multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)

            if let book = item.book, !book.title.isEmpty {
                Button {
                    if let route = item.bookDestination { container.open(route: route) }
                } label: {
                HStack(spacing: 8) {
                    EKitapligimRemoteCover(urlString: book.coverUrl ?? "", title: book.title, author: book.author)
                        .frame(width: 26, height: 38)
                        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
                    VStack(alignment: .leading, spacing: 1) {
                        Text(book.title)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(EKitapligimPalette.ink)
                            .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                        if !book.author.isEmpty {
                            Text(book.author)
                                .font(.caption2)
                                .foregroundStyle(EKitapligimPalette.muted)
                                .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)
                        }
                    }
                    Spacer(minLength: 0)
                }
                .padding(8)
                .background(EKitapligimPalette.surfaceAlt)
                .clipShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
                }.buttonStyle(.plain).disabled(item.bookDestination == nil)
                    .accessibilityIdentifier("live.book.\(item.id)")
                    .accessibilityHint(CommunityDesignL10n.text("activity.book"))
            }

        }
    }

    private var linkedMessage: some View {
        let runs = ActivityLinks.runs(message: EKitapligimFormat.plainText(item.message),
                                     actor: item.actor?.username ?? "", memberRoute: item.memberDestination,
                                     book: item.book?.title ?? "", bookRoute: item.bookDestination)
        var attributed = AttributedString()
        var routes: [URL: AppRoute] = [:]
        for run in runs {
            var text = AttributedString(run.text)
            if let route = run.route, let url = URL(string: "ekitapligim://" + route.nativeRoute) {
                text.link = url
                routes[url] = route
            }
            attributed.append(text)
        }
        let destinations = routes
        return Text(attributed).tint(CommunityStyle.teal)
            .environment(\.openURL, OpenURLAction { url in
                guard let route = destinations[url] else { return .discarded }
                container.open(route: route)
                return .handled
            })
    }

    private var hasDestination: Bool {
        resolvedRoute != nil || item.bookDestination != nil
    }

    private var resolvedRoute: AppRoute? {
        item.nativeDestination
    }

    private func openActivity() {
        if let route = resolvedRoute {
            container.open(route: route)
        } else if let route = item.bookDestination {
            container.open(route: route)
        }
    }


}

/// Android renders one colour and label per activity type; unknown types fall back to a neutral style.
enum LiveActivityKind {
    case reading
    case wantToRead
    case favorite
    case listening
    case audioFavorite
    case audioSaved
    case audioLater
    case audioCompleted
    case premium
    case vip
    case finished
    case review
    case comment
    case agenda
    case chat
    case member
    case request
    case other

    init(rawValue: String) {
        switch rawValue.lowercased() {
        case "audio_listening_started", "audiobook_listening_started", "audio_started", "listening", "audio_progress", "audiobook_progress", "audio_shelf_changed": self = .listening
        case "audio_favorite", "audio_favorite_added", "audiobook_favorite", "audiobook_favorite_added": self = .audioFavorite
        case "audio_saved": self = .audioSaved
        case "audio_later": self = .audioLater
        case "audio_completed", "audiobook_completed": self = .audioCompleted
        case "premium", "premium_upgrade", "user_upgrade": self = .premium
        case "vip", "vip_upgrade": self = .vip
        case "reading", "reading_progress", "progress": self = .reading
        case "want_to_read": self = .wantToRead
        case "favorite", "favorite_added", "book_favorite": self = .favorite
        case "read", "finished", "book_finished", "completed": self = .finished
        case "review", "book_review", "rating": self = .review
        case "comment", "book_comment", "post": self = .comment
        case "agenda", "book_agenda", "agenda_post": self = .agenda
        case "chat", "chat_message": self = .chat
        case "member", "new_member", "registration": self = .member
        case "request", "book_request": self = .request
        default: self = .other
        }
    }

    var title: String {
        switch self {
        case .listening: CommunityRefreshL10n.text("activity.listening")
        case .audioFavorite: CommunityRefreshL10n.text("activity.audioFavorite")
        case .audioSaved: CommunityRefreshL10n.text("activity.audioSaved")
        case .audioLater: CommunityRefreshL10n.text("activity.audioLater")
        case .audioCompleted: CommunityRefreshL10n.text("activity.audioCompleted")
        case .premium: CommunityRefreshL10n.text("activity.premium")
        case .vip: VipL10n.text("vipBadge")
        case .reading: L10n.liveActivityTypeReading
        case .wantToRead: L10n.libraryTabWantToRead
        case .favorite: L10n.libraryShelfFavorites
        case .finished: L10n.liveActivityTypeRead
        case .review: L10n.liveActivityTypeReview
        case .comment: L10n.liveActivityTypeComment
        case .agenda: L10n.liveActivityTypeAgenda
        case .chat: L10n.liveActivityTypeChat
        case .member: L10n.liveActivityTypeJoin
        case .request: L10n.liveActivityTypeRequest
        case .other: L10n.liveActivityTypeGeneric
        }
    }

    var systemImage: String {
        switch self {
        case .listening: "headphones"
        case .audioFavorite: "heart.fill"
        case .audioSaved: "bookmark.fill"
        case .audioLater: "headphones"
        case .audioCompleted: "checkmark.circle.fill"
        case .premium: "crown.fill"
        case .vip: "diamond.fill"
        case .reading: "book.pages.fill"
        case .wantToRead: "clock.fill"
        case .favorite: "heart.fill"
        case .finished: "checkmark.seal.fill"
        case .review: "star.fill"
        case .comment: "bubble.right.fill"
        case .agenda: "square.text.square.fill"
        case .chat: "bubble.left.and.text.bubble.right.fill"
        case .member: "person.crop.circle.badge.plus"
        case .request: "tray.and.arrow.down.fill"
        case .other: "sparkles"
        }
    }

    var tint: Color {
        switch self {
        case .listening: EKitapligimPalette.teal
        case .audioFavorite: EKitapligimPalette.liveRed
        case .audioSaved, .audioLater: EKitapligimPalette.teal
        case .audioCompleted: EKitapligimPalette.success
        case .premium: EKitapligimPalette.gold
        case .vip: Color(hex: 0x7B5BC4)
        case .reading: EKitapligimPalette.teal
        case .wantToRead: EKitapligimPalette.teal
        case .favorite: EKitapligimPalette.liveRed
        case .finished: EKitapligimPalette.success
        case .review: EKitapligimPalette.gold
        case .comment: EKitapligimPalette.agendaPurple
        case .agenda: EKitapligimPalette.agendaPurple
        case .chat: EKitapligimPalette.chatTeal
        case .member: EKitapligimPalette.liveOrange
        case .request: EKitapligimPalette.liveRed
        case .other: EKitapligimPalette.muted
        }
    }
}

// MARK: - Son Premium üyeler

/// Recent Premium and VIP members above the public live feed (Android "Son Premium üyeler").
struct RecentPremiumMembersStrip: View {
    @EnvironmentObject private var container: AppContainer
    let members: [RecentPremiumMemberDTO]

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(VipL10n.text("recentPremiumMembers"), systemImage: "crown.fill")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(EKitapligimPalette.ink)
                .labelStyle(.titleAndIcon)
                .accessibilityAddTraits(.isHeader)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(alignment: .top, spacing: 12) {
                    ForEach(members) { member in
                        Button {
                            if let route = member.memberDestination { container.open(route: route) }
                        } label: {
                            VStack(spacing: 6) {
                                MembershipAvatar(tier: member.membershipTier, urlString: member.avatarUrl,
                                                 username: member.username, size: 52, userID: member.id)
                                Text(member.membershipTier.namePrefix + member.username)
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(member.membershipTier == .vip ? VipStyle.ink : EKitapligimPalette.ink)
                                    .lineLimit(2)
                                    .multilineTextAlignment(.center)
                                    .frame(width: 76)
                            }
                            .frame(minWidth: 76, minHeight: 44)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(member.memberDestination == nil)
                        .accessibilityLabel(member.username)
                        .accessibilityValue(member.membershipTier == .vip ? VipL10n.text("vipMember") : L10n.profileRolePremiumMember)
                    }
                }
                .padding(.vertical, 2)
            }
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(EKitapligimPalette.paper, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(EKitapligimPalette.border) }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("live.recentPremiumMembers")
    }
}
