import Foundation

/// Mirrors the Android `AppRoutes` table so both apps resolve the same deep links.
public enum AppRoute: Hashable, Identifiable, Sendable {
    case home
    case aiAssistant(bookID: Int?)
    case aiCollections(slug: String?)
    case login
    case register
    case catalog
    case audiobooks
    case audiobook(Int)
    case audioLibrary(tab: String)
    case audioPlayer
    case bookDetail(Int)
    case reader(Int)
    case forum
    case forumDetail(Int)
    case thread(Int)
    case authors
    case publishers
    case requests
    case bookAgenda
    case bookAgendaPost(Int)
    case chat
    case chatRoom(Int)
    case liveActivity
    case giftWheel
    case members
    case member(Int)
    case messages
    case conversation(Int)
    case notifications
    case profile
    case profileEdit
    case library(tab: Int)
    case stats
    case myComments
    case premium
    /// A page of the website's shop, such as `magaza/cuzdan/`.
    case shop(page: String)

    public var id: String { nativeRoute }

    /// The Android-compatible native route string, used for notification payload parity.
    public var nativeRoute: String {
        switch self {
        case .home: "home"
        case .aiAssistant(let id): id.map { "ai-assistant/\($0)" } ?? "ai-assistant"
        case .aiCollections(let slug): slug.map { "ai-collections/\($0)" } ?? "ai-collections"
        case .login: "login"
        case .register: "register"
        case .catalog: "catalog"
        case .audiobooks: "audiobooks"
        case .audiobook(let id): "audiobook/\(id)"
        case .audioLibrary(let tab): "audiobooks/library/\(tab)"
        case .audioPlayer: "audio-player"
        case .bookDetail(let id): "detail/\(id)"
        case .reader(let id): "reader/\(id)"
        case .forum: "forum"
        case .forumDetail(let id): "forum/\(id)"
        case .thread(let id): "thread/\(id)"
        case .authors: "authors"
        case .publishers: "publishers"
        case .requests: "requests"
        case .bookAgenda: "book-agenda"
        case .bookAgendaPost(let id): "book-agenda/\(id)"
        case .chat: "chat"
        case .chatRoom(let id): "chat/\(id)"
        case .liveActivity: "live-activity"
        case .giftWheel: "gift-wheel"
        case .members: "members"
        case .member(let id): "member/\(id)"
        case .messages: "messages"
        case .conversation(let id): "conversation/\(id)"
        case .notifications: "notifications"
        case .profile: "profile"
        case .profileEdit: "profile/edit"
        case .library(let tab): "library/\(tab)"
        case .stats: "stats"
        case .myComments: "my-comments"
        case .premium: "premium"
        case .shop(let page): "shop/" + page
        }
    }

    /// Routes that require a signed-in session before they can show anything useful.
    public var requiresAuthentication: Bool {
        switch self {
        case .profile, .profileEdit, .library, .stats, .myComments, .notifications, .messages, .conversation, .audioLibrary, .audioPlayer:
            true
        default:
            false
        }
    }
}

public struct DeepLinkParser: Sendable {
    public init() {}

    public func parse(_ rawURL: String) -> AppRoute? {
        guard let url = URL(string: rawURL) else { return nil }
        let host = (url.host ?? "").lowercased()
        if !host.isEmpty, !["ekitapligim.com", "www.ekitapligim.com"].contains(host) { return nil }
        let segments = url.path.split(separator: "/").map(String.init)
        guard let first = segments.first?.lowercased() else { return host.isEmpty ? nil : .home }
        let id = segments.last.flatMap(Self.trailingID)

        switch first {
        case "sesli-kitaplar":
            guard url.scheme?.lowercased() == "https", url.user == nil, url.password == nil,
                  url.port == nil || url.port == 443 else { return nil }
            if segments.count == 1 { return .audiobooks }
            if segments[1].lowercased() == "library", segments.count == 2 {
                let tabs = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.filter { $0.name == "tab" } ?? []
                guard tabs.count <= 1 else { return nil }
                let tab = tabs.first?.value ?? "saved"
                return Self.audioLibraryTabs.contains(tab) ? .audioLibrary(tab: tab) : nil
            }
            guard segments.count == 2, let bookID = Int(segments[1]), bookID > 0, bookID <= Int32.max else { return nil }
            return .audiobook(bookID)
        case "hediye-carki":
            return segments.count == 1 ? .giftWheel : nil
        case "asistan":
            return segments.count == 1 ? .aiAssistant(bookID: nil) : nil
        case "ai-collections":
            return parseNativeRoute(segments.joined(separator: "/"))
        case "koleksiyonlar":
            if segments.count == 1 { return .aiCollections(slug: nil) }
            return segments.count == 2 && AIPolicy.validSlug(segments[1]) ? .aiCollections(slug: segments[1]) : nil
        case "books", "konular":
            return id.map(AppRoute.bookDetail) ?? .catalog
        case "threads":
            return id.map(AppRoute.thread) ?? .forum
        case "forum", "forums":
            return id.map(AppRoute.forumDetail) ?? .forum
        case "live-activity":
            return .liveActivity
        case "kitap-gundemi":
            return id.map(AppRoute.bookAgendaPost) ?? .bookAgenda
        case "chat":
            let roomID = segments.dropFirst().compactMap(Self.trailingID).first
            return roomID.map(AppRoute.chatRoom) ?? .chat
        case "kullanicilar", "members":
            return id.map(AppRoute.member) ?? .members
        case "book-authors", "authors":
            return .authors
        case "book-publishers", "publishers":
            return .publishers
        case "book-requests":
            return .requests
        case "magaza":
            guard url.scheme == nil || url.scheme?.lowercased() == "https", segments.count <= 2 else { return nil }
            let section = segments.count == 2 ? segments[1].lowercased() + "/" : ""
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.percentEncodedQuery.map { "?" + $0 } ?? ""
            return .shop(page: ReaderShopPolicy.safePage("magaza/" + section + query))
        default:
            return nil
        }
    }

    public func parseNativeRoute(_ rawRoute: String?) -> AppRoute? {
        guard let route = rawRoute?.trimmingCharacters(in: .whitespacesAndNewlines), !route.isEmpty else {
            return nil
        }
        if route.contains("://") { return nil }

        let normalized = route.trimmingCharacters(in: CharacterSet(charactersIn: "/")).lowercased()
        let segments = normalized.split(separator: "/").map(String.init)
        guard let first = segments.first else { return nil }
        let id = segments.count == 2 ? Int(segments[1]) : nil

        if normalized == "profile/edit" { return .profileEdit }
        if normalized == "my-comments" { return .myComments }
        if normalized == "live-activity" { return .liveActivity }

        switch first {
        case "audiobooks":
            if segments.count == 1 { return .audiobooks }
            guard segments[1] == "library" else { return nil }
            if segments.count == 2 { return .audioLibrary(tab: "saved") }
            guard segments.count == 3, Self.audioLibraryTabs.contains(segments[2]) else { return nil }
            return .audioLibrary(tab: segments[2])
        case "audiobook":
            return id.flatMap { $0 > 0 && $0 <= Int32.max ? .audiobook($0) : nil }
        case "audio-player":
            return segments.count == 1 ? .audioPlayer : nil
        case "gift-wheel", "hediye-carki":
            return segments.count == 1 ? .giftWheel : nil
        case "ai-assistant":
            if segments.count == 1 { return .aiAssistant(bookID: nil) }
            return id.flatMap { $0 > 0 ? .aiAssistant(bookID: $0) : nil }
        case "ai-collections":
            if segments.count == 1 { return .aiCollections(slug: nil) }
            return segments.count == 2 && AIPolicy.validSlug(segments[1]) ? .aiCollections(slug: segments[1]) : nil
        case "home": return .home
        case "login": return .login
        case "register": return .register
        case "catalog": return .catalog
        case "detail": return id.map(AppRoute.bookDetail)
        case "reader": return id.map(AppRoute.reader)
        case "forum": return id.map(AppRoute.forumDetail) ?? (segments.count == 1 ? .forum : nil)
        case "thread": return id.map(AppRoute.thread)
        case "authors": return .authors
        case "publishers": return .publishers
        case "requests": return .requests
        case "book-agenda": return id.map(AppRoute.bookAgendaPost) ?? (segments.count == 1 ? .bookAgenda : nil)
        case "chat": return id.map(AppRoute.chatRoom) ?? (segments.count == 1 ? .chat : nil)
        case "members": return .members
        case "member": return id.map(AppRoute.member)
        case "messages": return .messages
        case "conversation": return id.map(AppRoute.conversation)
        case "notifications": return .notifications
        case "profile": return segments.count == 1 ? .profile : nil
        case "library": return .library(tab: id ?? 0)
        case "stats": return .stats
        case "premium": return .premium
        case "shop": return segments.count == 1 ? .shop(page: ReaderShopPolicy.front) : nil
        default: return nil
        }
    }

    public func parseNotification(
        appRoute: String?,
        targetURL: String?,
        contentID: Int? = nil,
        type: String? = nil,
        action: String? = nil,
        actorUserID: Int? = nil
    ) -> AppRoute? {
        let normalizedType = (type ?? "").lowercased()
        let normalizedAction = (action ?? "").lowercased()
        if normalizedType.contains("ai_assistant") || normalizedType.hasPrefix("ek_ai_") || normalizedAction.hasPrefix("ai_") {
            return .aiAssistant(bookID: nil)
        }

        if normalizedAction == "book_request_new" { return .requests }

        // The API falls back to the sender's profile for these; the website opens the shop.
        switch normalizedAction {
        case "ek_shop_gift": return .shop(page: "magaza/?hediyelerim")
        case "ek_shop_pair", "ek_shop_paired": return .shop(page: "magaza/?ortaklik")
        case "ek_shop_club": return .shop(page: "magaza/?odalar")
        case "ek_shop_jeton": return .shop(page: "magaza/cuzdan/")
        case "ek_shop_vip": return .requests
        default: break
        }

        if let socialID = Self.socialPostID(type: normalizedType, contentID: contentID), socialID > 0 {
            return .bookAgendaPost(socialID)
        }

        if let route = parseNativeRoute(appRoute),
           route != .notifications,
           !Self.shouldIgnoreStaleAppRoute(route, type: normalizedType, action: normalizedAction) {
            return route
        }
        if let targetURL, let route = parse(targetURL) { return route }

        if let member = Self.memberRoute(
            type: normalizedType,
            action: normalizedAction,
            contentID: contentID,
            actorUserID: actorUserID
        ) {
            return member
        }

        if normalizedType.contains("conversation") {
            if let contentID, contentID > 0, normalizedType == "conversation" {
                return .conversation(contentID)
            }
            return .messages
        }

        if normalizedType.contains("chat") || normalizedType.contains("siropu_chat") {
            if let contentID, contentID > 0 {
                return .chatRoom(contentID)
            }
            return .chat
        }

        guard let contentID, contentID > 0 else {
            return normalizedType.hasPrefix("chat") ? .chat : nil
        }
        switch normalizedType {
        case "post", "thread", "forum_post":
            return .thread(contentID)
        case "book_agenda", "social_post", "kitap_gundemi", "ek_social_post", "ek_social_comment":
            return .bookAgendaPost(contentID)
        case "chat", "chat_message", "siropu_chat_room_message":
            return .chatRoom(contentID)
        case "ek_reading_invitation":
            return .bookDetail(contentID)
        default:
            return nil
        }
    }

    private static func socialPostID(type: String, contentID: Int?) -> Int? {
        let isSocial = [
            "ek_social_post", "ek_social_comment", "social_post", "book_agenda", "kitap_gundemi"
        ].contains(type) || type.contains("social_post")
        guard isSocial else { return nil }
        if type == "ek_social_comment" { return nil }
        return (contentID ?? 0) > 0 ? contentID : nil
    }

    private static func shouldIgnoreStaleAppRoute(_ route: AppRoute, type: String, action: String) -> Bool {
        let isMemberAlert = ["user", "member", "profile_post", "profile_post_comment"].contains(type)
            || type.contains("profile_visitor")
            || ["following", "follow", "visit", "profile_view", "profile_visit", "profile_visitor"].contains(action)
        if !isMemberAlert { return false }
        switch route {
        case .thread, .bookDetail: return true
        default: return false
        }
    }

    private static func memberRoute(
        type: String,
        action: String,
        contentID: Int?,
        actorUserID: Int?
    ) -> AppRoute? {
        if action == "book_request_new" { return nil }
        let isMemberAlert = ["user", "member", "profile_post", "profile_post_comment"].contains(type)
            || type.contains("profile_visitor")
            || ["following", "follow", "visit", "profile_view", "profile_visit", "profile_visitor"].contains(action)
        guard isMemberAlert else { return nil }
        if let actorUserID, actorUserID > 0 { return .member(actorUserID) }
        if ["user", "member"].contains(type), let contentID, contentID > 0 { return .member(contentID) }
        return nil
    }

    private static let audioLibraryTabs: Set<String> = ["saved", "listening", "completed", "later", "favorite", "history"]

    private static func trailingID(_ value: String) -> Int? {
        let digits = value.reversed().prefix(while: { $0.isNumber }).reversed()
        return Int(String(digits))
    }
}
