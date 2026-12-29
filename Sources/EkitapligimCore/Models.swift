import Foundation

public struct SiteStatsDTO: Decodable, Equatable, Sendable {
    public let totalBooks: Int
    public let totalAuthors: Int
    public let totalPublishers: Int
    public let totalCategories: Int
    public let totalDownloadableBooks: Int
    public let booksWithCover: Int
    public let booksWithSummary: Int
    public let lastRebuildDate: Int
    public let newYear2027: Bool?

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        totalBooks = try container.decodeIfPresent(Int.self, forKey: .totalBooks) ?? 0
        totalAuthors = try container.decodeIfPresent(Int.self, forKey: .totalAuthors) ?? 0
        totalPublishers = try container.decodeIfPresent(Int.self, forKey: .totalPublishers) ?? 0
        totalCategories = try container.decodeIfPresent(Int.self, forKey: .totalCategories) ?? 0
        totalDownloadableBooks = try container.decodeIfPresent(Int.self, forKey: .totalDownloadableBooks) ?? 0
        booksWithCover = try container.decodeIfPresent(Int.self, forKey: .booksWithCover) ?? 0
        booksWithSummary = try container.decodeIfPresent(Int.self, forKey: .booksWithSummary) ?? 0
        // Older endpoints omit the campaign flag. Only an explicit JSON boolean changes the theme.
        newYear2027 = try? container.decode(Bool.self, forKey: .newYear2027)
        lastRebuildDate = try container.decodeIfPresent(Int.self, forKey: .lastRebuildDate) ?? 0
    }

    private enum CodingKeys: String, CodingKey {
        case totalBooks
        case totalAuthors
        case totalPublishers
        case totalCategories
        case totalDownloadableBooks
        case booksWithCover
        case booksWithSummary
        case lastRebuildDate
        case newYear2027
    }
}

public enum DirectoryKind: String, CaseIterable, Sendable {
    case author
    case publisher

    public var path: String {
        switch self {
        case .author: "authors"
        case .publisher: "publishers"
        }
    }
}

public struct DirectoryItemDTO: Decodable, Equatable, Identifiable, Sendable {
    public let id: String
    public let name: String
    public let slug: String
    public let bookCount: Int
    public let kind: String

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeFlexibleString(forKey: .id, fallbackKeys: [.slug])
        self.name = try container.decodeIfPresent(String.self, forKey: .name)
            ?? container.decodeIfPresent(String.self, forKey: .title)
            ?? ""
        self.slug = try container.decodeIfPresent(String.self, forKey: .slug) ?? id
        self.bookCount = try container.decodeIfPresent(Int.self, forKey: .bookCount) ?? 0
        self.kind = try container.decodeIfPresent(String.self, forKey: .kind) ?? ""
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case title
        case slug
        case bookCount
        case kind
    }
}

public struct DirectoryPageDTO: Decodable, Equatable, Sendable {
    public let items: [DirectoryItemDTO]
    public let currentPage: Int
    public let lastPage: Int
    public let total: Int

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.items = try container.decodeIfPresent([DirectoryItemDTO].self, forKey: .authors)
            ?? container.decodeIfPresent([DirectoryItemDTO].self, forKey: .publishers)
            ?? container.decodeIfPresent([DirectoryItemDTO].self, forKey: .items)
            ?? []
        let pagination = try container.decodeIfPresent(DirectoryPaginationDTO.self, forKey: .pagination)
        self.currentPage = pagination?.page ?? 1
        self.lastPage = pagination?.pages ?? 1
        self.total = pagination?.total ?? items.count
    }

    public func displayTotals(
        kind: DirectoryKind,
        stats: SiteStatsDTO?,
        loadedBookCount: Int,
        existingBookTotal: Int,
        isSearching: Bool
    ) -> (entries: Int, books: Int) {
        var entries = total
        if !isSearching, total <= items.count, let stats {
            entries = kind == .author ? stats.totalAuthors : stats.totalPublishers
        }
        entries = max(entries, items.count)

        if isSearching {
            return (entries, loadedBookCount)
        }
        if let stats, stats.totalBooks > 0 {
            return (entries, stats.totalBooks)
        }
        return (entries, existingBookTotal > 0 ? existingBookTotal : loadedBookCount)
    }

    private enum CodingKeys: String, CodingKey {
        case authors
        case publishers
        case items
        case pagination
    }
}

private struct DirectoryPaginationDTO: Decodable, Equatable, Sendable {
    let page: Int?
    let pages: Int?
    let total: Int?
}

public struct BookRequestDTO: Decodable, Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let author: String
    public let isbn: String
    public let requestedBy: String
    public let userId: Int?
    public let voteCount: Int
    public let status: String
    public let bookId: String?
    /// Cover of the catalog book a fulfilled request was shelved as; nil while still requested.
    public let coverUrl: String?
    public let createdAt: Int

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeFlexibleString(forKey: .id, fallbackKeys: [.requestId])
        self.title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        self.author = try container.decodeIfPresent(String.self, forKey: .author) ?? ""
        self.isbn = (try? container.decodeFlexibleString(forKey: .isbn)) ?? ""
        self.requestedBy = try container.decodeIfPresent(String.self, forKey: .requestedBy) ?? ""
        let parsedUserID = container.decodeFlexibleInt(forKey: .userId, fallbackKeys: [.requestedByUserId])
        self.userId = parsedUserID > 0 ? parsedUserID : nil
        self.voteCount = try container.decodeIfPresent(Int.self, forKey: .voteCount) ?? 0
        self.status = try container.decodeIfPresent(String.self, forKey: .status) ?? "PENDING"
        let book = try? container.decodeIfPresent(LinkedBook.self, forKey: .book)
        var parsedBookID = try container.decodeFlexibleString(forKey: .bookId, fallbackKeys: [.threadId, .bookThreadId])
        if parsedBookID.isEmpty || parsedBookID == "0" { parsedBookID = book?.id ?? "" }
        self.bookId = parsedBookID.isEmpty || parsedBookID == "0" ? nil : parsedBookID
        let cover = book?.coverUrl?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        self.coverUrl = cover.isEmpty ? nil : cover
        self.createdAt = container.decodeFlexibleInt(forKey: .createdAt)
    }

    /// Real cover for a fulfilled request that is linked to an openable catalog book.
    public var fulfilledCoverURL: String? {
        fulfilledBookID == nil ? nil : coverUrl
    }

    private struct LinkedBook: Decodable {
        let id: String
        let coverUrl: String?

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            id = try container.decodeFlexibleString(forKey: .id, fallbackKeys: [.threadId])
            coverUrl = try container.decodeIfPresent(String.self, forKey: .coverUrl)
        }

        private enum CodingKeys: String, CodingKey { case id, threadId, coverUrl }
    }

    /// Android `SocialScreen` only enables upvote while the request is still `PENDING`.
    public var allowsVote: Bool {
        status.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == "PENDING"
    }

    public var isAcquired: Bool {
        status.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() == "ACQUIRED"
    }

    public var fulfilledBookID: String? {
        guard isAcquired, let bookId, !bookId.isEmpty else { return nil }
        return bookId
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case requestId
        case title
        case author
        case requestedBy
        case isbn
        case userId
        case requestedByUserId
        case voteCount
        case status
        case bookId
        case threadId
        case bookThreadId
        case book
        case createdAt
    }
}

/// Site-wide request totals from the server; never derived from the rows loaded so far.
public struct BookRequestStatsDTO: Decodable, Equatable, Sendable {
    public let total: Int
    public let pending: Int
    public let acquired: Int
    public let rejected: Int
    public let support: Int

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        total = container.decodeFlexibleInt(forKey: .total)
        pending = container.decodeFlexibleInt(forKey: .pending)
        acquired = container.decodeFlexibleInt(forKey: .acquired)
        rejected = container.decodeFlexibleInt(forKey: .rejected)
        support = container.decodeFlexibleInt(forKey: .support)
    }

    private enum CodingKeys: String, CodingKey { case total, pending, acquired, rejected, support }
}

public struct BookRequestsPageDTO: Decodable, Equatable, Sendable {
    public let items: [BookRequestDTO]
    public let requestQuota: BookRequestQuotaDTO?
    /// Nil from servers that predate site-wide totals.
    public let stats: BookRequestStatsDTO?
    public let page: Int
    public let hasMore: Bool

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.items = try container.decodeIfPresent([BookRequestDTO].self, forKey: .bookRequests)
            ?? container.decodeIfPresent([BookRequestDTO].self, forKey: .items)
            ?? []
        self.requestQuota = try container.decodeIfPresent(BookRequestQuotaDTO.self, forKey: .requestQuota)
        self.stats = try? container.decodeIfPresent(BookRequestStatsDTO.self, forKey: .stats)
        let pagination = try? container.decodeIfPresent(Pagination.self, forKey: .pagination)
        self.page = max(1, pagination?.page ?? 1)
        self.hasMore = pagination?.hasMore ?? false
    }

    private struct Pagination: Decodable {
        let page: Int
        let hasMore: Bool

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            page = container.decodeFlexibleInt(forKey: .page, default: 1)
            let pages = container.decodeFlexibleInt(forKey: .pages, default: 1)
            hasMore = (try? container.decodeIfPresent(Bool.self, forKey: .hasMore)) ?? (page < pages)
        }

        private enum CodingKeys: String, CodingKey { case page, pages, hasMore }
    }

    private enum CodingKeys: String, CodingKey {
        case bookRequests
        case items
        case requestQuota
        case stats
        case pagination
    }
}

public struct BookRequestEnvelopeDTO: Decodable, Equatable, Sendable {
    public let request: BookRequestDTO

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.request = try container.decodeIfPresent(BookRequestDTO.self, forKey: .request)
            ?? container.decode(BookRequestDTO.self, forKey: .bookRequest)
    }

    private enum CodingKeys: String, CodingKey {
        case request
        case bookRequest
    }
}

public struct BookRequestVoteDTO: Decodable, Equatable, Sendable {
    public let success: Bool
    public let voted: Bool
    public let voteCount: Int
}

public struct ConversationParticipantDTO: Decodable, Equatable, Identifiable, Sendable {
    public let id: String
    public let username: String
    public let avatarUrl: String
    public let isActive: Bool
}

public struct ConversationMessageDTO: Decodable, Equatable, Identifiable, Sendable {
    public let id: String
    public let conversationId: Int
    public let userId: Int
    public let username: String
    public let message: String
    public let messageDate: Int
    public let avatarUrl: String
    public let isMine: Bool
    public let richMessage: String?
    public let images: [ConversationImageDTO]

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeFlexibleString(forKey: .id, fallbackKeys: [.messageId])
        conversationId = values.decodeFlexibleInt(forKey: .conversationId)
        userId = values.decodeFlexibleInt(forKey: .userId)
        username = try values.decodeIfPresent(String.self, forKey: .username) ?? ""
        message = try values.decodeIfPresent(String.self, forKey: .message) ?? ""
        messageDate = try values.decodeIfPresent(Int.self, forKey: .messageDate) ?? 0
        avatarUrl = try values.decodeIfPresent(String.self, forKey: .avatarUrl) ?? ""
        isMine = try values.decodeIfPresent(Bool.self, forKey: .isMine) ?? false
        richMessage = try values.decodeIfPresent(String.self, forKey: .messageRaw)
            ?? values.decodeIfPresent(String.self, forKey: .richMessage)
        images = (try? values.decode([ConversationImageDTO].self, forKey: .images)) ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case id, messageId, conversationId, userId, username, message, messageDate, avatarUrl, isMine
        case messageRaw, richMessage, images
    }
}

public struct ConversationImageDTO: Decodable, Equatable, Identifiable, Sendable {
    public let id: String
    public let filename: String
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decodeFlexibleString(forKey: .id)
        filename = try values.decodeIfPresent(String.self, forKey: .filename) ?? ""
    }
    private enum CodingKeys: String, CodingKey { case id, filename }
}

public struct ConversationDTO: Decodable, Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let starterUsername: String
    public let lastMessageDate: Int
    public let lastMessageUsername: String
    public let replyCount: Int
    public let isUnread: Bool
    public let isStarred: Bool
    public let canReply: Bool
    public let participants: [ConversationParticipantDTO]
    public let preview: String
    public let lastMessage: ConversationMessageDTO?

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeFlexibleString(forKey: .id, fallbackKeys: [.conversationId])
        self.title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        self.starterUsername = try container.decodeIfPresent(String.self, forKey: .starterUsername) ?? ""
        self.lastMessageDate = try container.decodeIfPresent(Int.self, forKey: .lastMessageDate) ?? 0
        self.lastMessageUsername = try container.decodeIfPresent(String.self, forKey: .lastMessageUsername) ?? ""
        self.replyCount = try container.decodeIfPresent(Int.self, forKey: .replyCount) ?? 0
        self.isUnread = try container.decodeIfPresent(Bool.self, forKey: .isUnread) ?? false
        self.isStarred = try container.decodeIfPresent(Bool.self, forKey: .isStarred) ?? false
        self.canReply = try container.decodeIfPresent(Bool.self, forKey: .canReply) ?? false
        self.participants = try container.decodeIfPresent([ConversationParticipantDTO].self, forKey: .participants) ?? []
        self.preview = try container.decodeIfPresent(String.self, forKey: .preview) ?? ""
        self.lastMessage = try container.decodeIfPresent(ConversationMessageDTO.self, forKey: .lastMessage)
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case conversationId
        case title
        case starterUsername
        case lastMessageDate
        case lastMessageUsername
        case replyCount
        case isUnread
        case isStarred
        case canReply
        case participants
        case preview
        case lastMessage
    }
}

public struct ConversationsPageDTO: Decodable, Equatable, Sendable {
    public let items: [ConversationDTO]
    public let currentPage: Int
    public let lastPage: Int
    public let total: Int

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.items = try container.decodeIfPresent([ConversationDTO].self, forKey: .conversations)
            ?? container.decodeIfPresent([ConversationDTO].self, forKey: .items)
            ?? []
        let pagination = try container.decodeIfPresent(DirectoryPaginationDTO.self, forKey: .pagination)
        self.currentPage = pagination?.page ?? 1
        self.lastPage = pagination?.pages ?? 1
        self.total = pagination?.total ?? items.count
    }

    private enum CodingKeys: String, CodingKey {
        case conversations
        case items
        case pagination
    }
}

public struct ConversationDetailDTO: Decodable, Equatable, Sendable {
    public let conversation: ConversationDTO
    public let messages: [ConversationMessageDTO]
    public let currentPage: Int
    public let lastPage: Int

    public init(conversation: ConversationDTO, messages: [ConversationMessageDTO], currentPage: Int = 1, lastPage: Int = 1) {
        self.conversation = conversation; self.messages = messages
        self.currentPage = currentPage; self.lastPage = lastPage
    }
    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        conversation = try values.decode(ConversationDTO.self, forKey: .conversation)
        messages = try values.decodeIfPresent([ConversationMessageDTO].self, forKey: .messages) ?? []
        let pagination = try values.decodeIfPresent(DirectoryPaginationDTO.self, forKey: .pagination)
        currentPage = max(1, pagination?.page ?? 1)
        lastPage = max(currentPage, pagination?.pages ?? 1)
    }
    private enum CodingKeys: String, CodingKey { case conversation, messages, pagination }
}

public struct ConversationReplyDTO: Decodable, Equatable, Sendable {
    public let success: Bool
    public let conversation: ConversationDTO
    public let message: ConversationMessageDTO
}

public struct ConversationCreateDTO: Decodable, Equatable, Sendable {
    public let success: Bool
    public let conversation: ConversationDTO
    public let messages: [ConversationMessageDTO]
}

public struct MemberDTO: Decodable, Equatable, Identifiable, Sendable {
    public let id: String
    public let username: String
    public let userTitle: String
    public let messageCount: Int
    public let reactionScore: Int
    public let registerDate: Int
    public let lastActivity: Int
    public let isOnline: Bool
    public let avatarUrl: String
    public let isStaff: Bool
    public let isFollowed: Bool
    public let canFollow: Bool
    public let roleLabel: String
    public let showVerifiedBadge: Bool
    public let isPremium: Bool
    public let roleType: String
    public let about: String
    public let location: String
    public let website: String
    public let canConverse: Bool
    /// VIP Premium display identity; never used to grant access.
    public let isVipSupporter: Bool

    public var membershipTier: MembershipTier {
        isVipSupporter ? .vip : (isPremium ? .premium : .member)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeFlexibleString(forKey: .id, fallbackKeys: [.userId])
        self.username = try container.decodeIfPresent(String.self, forKey: .username) ?? ""
        self.userTitle = try container.decodeIfPresent(String.self, forKey: .userTitle) ?? ""
        self.messageCount = try container.decodeIfPresent(Int.self, forKey: .messageCount) ?? 0
        self.reactionScore = try container.decodeIfPresent(Int.self, forKey: .reactionScore) ?? 0
        self.registerDate = try container.decodeIfPresent(Int.self, forKey: .registerDate) ?? 0
        self.lastActivity = try container.decodeIfPresent(Int.self, forKey: .lastActivity) ?? 0
        self.isOnline = try container.decodeIfPresent(Bool.self, forKey: .isOnline) ?? false
        self.avatarUrl = try container.decodeIfPresent(String.self, forKey: .avatarUrl) ?? ""
        self.isStaff = try container.decodeIfPresent(Bool.self, forKey: .isStaff) ?? false
        self.isFollowed = try container.decodeIfPresent(Bool.self, forKey: .isFollowed) ?? false
        self.canFollow = try container.decodeIfPresent(Bool.self, forKey: .canFollow) ?? false
        let role = try container.decodeIfPresent(UserRoleDTO.self, forKey: .role)
        self.roleLabel = try container.decodeIfPresent(String.self, forKey: .roleLabel) ?? role?.roleLabel ?? ""
        self.showVerifiedBadge = container.contains(.showVerifiedBadge)
            ? container.decodeFlexibleBool(forKey: .showVerifiedBadge) : role?.showVerifiedBadge ?? false
        self.roleType = try container.decodeIfPresent(String.self, forKey: .roleType) ?? role?.roleType ?? "member"
        let premiumFlag = container.contains(.isPremium)
            ? container.decodeFlexibleBool(forKey: .isPremium) : role?.isPremium ?? false
        self.isPremium = premiumFlag || self.roleType.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() == "premium"
        self.about = try container.decodeIfPresent(String.self, forKey: .about) ?? ""
        self.location = try container.decodeIfPresent(String.self, forKey: .location) ?? ""
        self.website = try container.decodeIfPresent(String.self, forKey: .website) ?? ""
        self.canConverse = try container.decodeIfPresent(Bool.self, forKey: .canConverse) ?? false
        self.isVipSupporter = container.contains(.isVipSupporter)
            ? container.decodeFlexibleBool(forKey: .isVipSupporter) : role?.isVipSupporter ?? false
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case userId
        case username
        case userTitle
        case messageCount
        case reactionScore
        case registerDate
        case lastActivity
        case isOnline
        case avatarUrl
        case isStaff
        case isFollowed
        case canFollow
        case roleLabel
        case showVerifiedBadge
        case isPremium, roleType, role
        case about
        case location
        case website
        case canConverse
        case isVipSupporter
    }
}

public struct MembersPageDTO: Decodable, Equatable, Sendable {
    public let members: [MemberDTO]
    public let currentPage: Int
    public let lastPage: Int
    public let total: Int

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.members = try container.decodeIfPresent([MemberDTO].self, forKey: .members)
            ?? container.decodeIfPresent([MemberDTO].self, forKey: .items)
            ?? []
        let pagination = try container.decodeIfPresent(DirectoryPaginationDTO.self, forKey: .pagination)
        self.currentPage = pagination?.page ?? 1
        self.lastPage = pagination?.pages ?? 1
        self.total = pagination?.total ?? members.count
    }

    private enum CodingKeys: String, CodingKey {
        case members
        case items
        case pagination
    }
}

public struct MemberEnvelopeDTO: Decodable, Equatable, Sendable {
    public let member: MemberDTO

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.member = try container.decodeIfPresent(MemberDTO.self, forKey: .member)
            ?? container.decode(MemberDTO.self, forKey: .profile)
    }

    private enum CodingKeys: String, CodingKey {
        case member
        case profile
    }
}

/// Full member-detail payload including public library snapshot (Android `MemberProfileDto` parity).
public struct MemberProfileDTO: Decodable, Equatable, Sendable {
    public let member: MemberDTO
    /// The member's own uploaded banner; nil when they have none.
    public let bannerUrl: String?
    public let library: [LibraryItemDTO]
    public let lastReadBook: LibraryItemDTO?
    public let readingCount: Int
    public let readCount: Int
    public let wantToReadCount: Int
    public let favoriteCount: Int
    public let listedCount: Int
    public let canViewProfile: Bool
    public let canConverse: Bool
    public let isIgnored: Bool
    public let canBlock: Bool
    public let canUnblock: Bool

    public var hasPublicLibrarySnapshot: Bool {
        !library.isEmpty
            || lastReadBook != nil
            || listedCount > 0
            || readingCount > 0
            || readCount > 0
            || wantToReadCount > 0
            || favoriteCount > 0
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: EnvelopeKeys.self)
        if container.contains(.member) {
            self = try MemberProfilePayload(from: container.superDecoder(forKey: .member)).asProfile()
        } else if container.contains(.profile) {
            self = try MemberProfilePayload(from: container.superDecoder(forKey: .profile)).asProfile()
        } else {
            self = try MemberProfilePayload(from: decoder).asProfile()
        }
    }

    private enum EnvelopeKeys: String, CodingKey {
        case member
        case profile
    }
}

private struct MemberProfilePayload: Decodable {
    let member: MemberDTO
    let bannerUrl: String?
    let library: [LibraryItemDTO]
    let lastReadBook: LibraryItemDTO?
    let readingCount: Int
    let readCount: Int
    let wantToReadCount: Int
    let favoriteCount: Int
    let listedCount: Int
    let canViewProfile: Bool
    let canConverse: Bool
    let isIgnored: Bool
    let canBlock: Bool
    let canUnblock: Bool

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.member = try MemberDTO(from: decoder)
        let banner = (try? container.decodeIfPresent(String.self, forKey: .bannerUrl)) ?? nil
        self.bannerUrl = banner.flatMap { $0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : $0 }
        self.library = try container.decodeIfPresent([LibraryItemDTO].self, forKey: .library) ?? []
        self.lastReadBook = try container.decodeIfPresent(LibraryItemDTO.self, forKey: .lastReadBook)
            ?? container.decodeIfPresent(LibraryItemDTO.self, forKey: .last_read_book)
        let counts: KeyedDecodingContainer<CountKeys>? = {
            if let shelfCounts = try? container.nestedContainer(keyedBy: CountKeys.self, forKey: .shelfCounts) {
                return shelfCounts
            }
            return try? container.nestedContainer(keyedBy: CountKeys.self, forKey: .shelf_counts)
        }()
        self.readingCount = try container.decodeIfPresent(Int.self, forKey: .readingCount)
            ?? container.decodeIfPresent(Int.self, forKey: .reading_count)
            ?? (try? counts?.decodeIfPresent(Int.self, forKey: .reading)) ?? 0
        self.readCount = try container.decodeIfPresent(Int.self, forKey: .readCount)
            ?? container.decodeIfPresent(Int.self, forKey: .read_count)
            ?? (try? counts?.decodeIfPresent(Int.self, forKey: .read)) ?? 0
        self.wantToReadCount = try container.decodeIfPresent(Int.self, forKey: .wantToReadCount)
            ?? container.decodeIfPresent(Int.self, forKey: .want_to_read_count)
            ?? (try? counts?.decodeIfPresent(Int.self, forKey: .want_to_read)) ?? 0
        self.favoriteCount = try container.decodeIfPresent(Int.self, forKey: .favoriteCount)
            ?? container.decodeIfPresent(Int.self, forKey: .favorite_count)
            ?? (try? counts?.decodeIfPresent(Int.self, forKey: .favorite)) ?? 0
        self.listedCount = try container.decodeIfPresent(Int.self, forKey: .listedCount)
            ?? container.decodeIfPresent(Int.self, forKey: .listed_count)
            ?? (try? counts?.decodeIfPresent(Int.self, forKey: .listed)) ?? 0
        self.canViewProfile = try container.decodeIfPresent(Bool.self, forKey: .canViewProfile)
            ?? container.decodeIfPresent(Bool.self, forKey: .can_view_profile)
            ?? true
        self.canConverse = try container.decodeIfPresent(Bool.self, forKey: .canConverse)
            ?? container.decodeIfPresent(Bool.self, forKey: .can_converse)
            ?? member.canConverse
        self.isIgnored = try container.decodeIfPresent(Bool.self, forKey: .isIgnored)
            ?? container.decodeIfPresent(Bool.self, forKey: .is_ignored)
            ?? false
        self.canBlock = try container.decodeIfPresent(Bool.self, forKey: .canBlock)
            ?? container.decodeIfPresent(Bool.self, forKey: .can_block)
            ?? false
        self.canUnblock = try container.decodeIfPresent(Bool.self, forKey: .canUnblock)
            ?? container.decodeIfPresent(Bool.self, forKey: .can_unblock)
            ?? false
    }

    func asProfile() -> MemberProfileDTO {
        MemberProfileDTO(
            member: member,
            bannerUrl: bannerUrl,
            library: library,
            lastReadBook: lastReadBook,
            readingCount: readingCount,
            readCount: readCount,
            wantToReadCount: wantToReadCount,
            favoriteCount: favoriteCount,
            listedCount: listedCount,
            canViewProfile: canViewProfile,
            canConverse: canConverse,
            isIgnored: isIgnored,
            canBlock: canBlock,
            canUnblock: canUnblock
        )
    }

    private enum CodingKeys: String, CodingKey {
        case bannerUrl
        case library
        case lastReadBook
        case last_read_book
        case shelfCounts
        case shelf_counts
        case readingCount
        case reading_count
        case readCount
        case read_count
        case wantToReadCount
        case want_to_read_count
        case favoriteCount
        case favorite_count
        case listedCount
        case listed_count
        case canViewProfile
        case can_view_profile
        case canConverse
        case can_converse
        case isIgnored
        case is_ignored
        case canBlock
        case can_block
        case canUnblock
        case can_unblock
    }

    private enum CountKeys: String, CodingKey {
        case reading
        case read
        case want_to_read
        case favorite
        case listed
    }
}

extension MemberProfileDTO {
    public init(
        member: MemberDTO,
        bannerUrl: String? = nil,
        library: [LibraryItemDTO],
        lastReadBook: LibraryItemDTO?,
        readingCount: Int,
        readCount: Int,
        wantToReadCount: Int,
        favoriteCount: Int,
        listedCount: Int,
        canViewProfile: Bool,
        canConverse: Bool,
        isIgnored: Bool,
        canBlock: Bool,
        canUnblock: Bool
    ) {
        self.member = member
        self.bannerUrl = bannerUrl
        self.library = library
        self.lastReadBook = lastReadBook
        self.readingCount = readingCount
        self.readCount = readCount
        self.wantToReadCount = wantToReadCount
        self.favoriteCount = favoriteCount
        self.listedCount = listedCount
        self.canViewProfile = canViewProfile
        self.canConverse = canConverse
        self.isIgnored = isIgnored
        self.canBlock = canBlock
        self.canUnblock = canUnblock
    }
}

public struct MemberFollowDTO: Decodable, Equatable, Sendable {
    public let success: Bool
    public let followed: Bool
    public let member: MemberDTO
}

public struct BookDTO: Decodable, Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let author: String
    public let publisher: String
    public let isbn: String
    public let category: String
    public let language: String
    public let publishYear: String
    public let description: String
    public let coverUrl: String
    public let pdfUrl: String
    public let pageCount: Int
    public let isPremiumOnly: Bool
    public let viewCount: Int?
    public let downloadCount: Int?
    public let reactionScore: Int?
    public let rating: Double?
    public let fileType: String?

    /// Android `displayBookFormat`: blank/unknown → "PDF / EPUB", else tr-TR uppercase.
    public var displayedFormat: String {
        let normalized = (fileType ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if normalized.isEmpty || normalized.compare("unknown", options: .caseInsensitive) == .orderedSame {
            return "PDF / EPUB"
        }
        return normalized.uppercased(with: Locale(identifier: "tr_TR"))
    }

    public var displayedDownloadCount: Int {
        if let downloadCount, downloadCount > 0 { return downloadCount }
        return viewCount ?? 0
    }
}


/// Android book-detail share: pdfUrl.ifBlank { site thread URL } and "$title — $author\n$url".
public enum BookShareFormatting {
    public static func urlString(pdfURL: String, bookID: String) -> String {
        let trimmed = pdfURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return "https://ekitapligim.com/threads/\(bookID)/"
        }
        return trimmed
    }

    public static func body(title: String, author: String, pdfURL: String, bookID: String) -> String {
        "\(title) — \(author)\n\(urlString(pdfURL: pdfURL, bookID: bookID))"
    }
}

public struct BookCommentDTO: Decodable, Equatable, Identifiable, Sendable {
    public let id: String
    public let bookId: String
    public let username: String
    public let message: String
    public let imageUrls: [String]
    public let rating: Int
    public let createdAt: Int
    public let userId: Int?

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeFlexibleString(forKey: .id, fallbackKeys: [.postId])
        self.bookId = try container.decodeFlexibleStringIfPresent(forKey: .bookId) ?? ""
        self.username = try container.decodeIfPresent(String.self, forKey: .username) ?? ""
        self.message = try container.decodeIfPresent(String.self, forKey: .message) ?? ""
        self.imageUrls = try container.decodeIfPresent([String].self, forKey: .imageUrls) ?? []
        self.rating = try container.decodeIfPresent(Int.self, forKey: .rating) ?? 0
        self.createdAt = try container.decodeIfPresent(Int.self, forKey: .createdAt)
            ?? container.decodeIfPresent(Int.self, forKey: .timestamp)
            ?? 0
        self.userId = try container.decodeIfPresent(Int.self, forKey: .userId)
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case postId
        case bookId
        case username
        case message
        case imageUrls
        case rating
        case createdAt
        case timestamp
        case userId
    }
}

public struct BookCommentsPageDTO: Decodable, Equatable, Sendable {
    public let comments: [BookCommentDTO]
    public let currentPage: Int
    public let lastPage: Int
    public let total: Int

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.comments = try container.decodeIfPresent([BookCommentDTO].self, forKey: .comments)
            ?? container.decodeIfPresent([BookCommentDTO].self, forKey: .items)
            ?? []
        let pagination = try container.decodeIfPresent(DirectoryPaginationDTO.self, forKey: .pagination)
        self.currentPage = pagination?.page ?? 1
        self.lastPage = pagination?.pages ?? 1
        self.total = pagination?.total ?? comments.count
    }

    private enum CodingKeys: String, CodingKey {
        case comments
        case items
        case pagination
    }
}

public struct BookCommentCreateDTO: Decodable, Equatable, Sendable {
    public let comment: BookCommentDTO?
    public let success: Bool
}

/// Decodes each element on its own and drops the ones that fail, so one bad item
/// (missing field, wrong type) does not fail the surrounding response.
public struct LossyDecodableArray<Element: Decodable>: Decodable {
    public let elements: [Element]

    public init(from decoder: Decoder) throws {
        var container = try decoder.unkeyedContainer()
        var result: [Element] = []
        while !container.isAtEnd {
            if let value = try? container.decode(Element.self) {
                result.append(value)
            } else {
                // Advance past the bad element; a failed decode does not move the index.
                _ = try? container.decode(SkippedElement.self)
            }
        }
        elements = result
    }

    private struct SkippedElement: Decodable {
        init(from decoder: Decoder) throws {}
    }
}

public struct BooksPageDTO: Decodable, Equatable, Sendable {
    public let books: [BookDTO]
    public let currentPage: Int
    public let lastPage: Int
    public let totalBooks: Int

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // One malformed record must not empty the whole catalog page.
        self.books = try container.decodeIfPresent(LossyDecodableArray<BookDTO>.self, forKey: .books)?.elements
            ?? container.decodeIfPresent(LossyDecodableArray<BookDTO>.self, forKey: .items)?.elements
            ?? []

        let pagination = try container.decodeIfPresent(BooksPaginationDTO.self, forKey: .pagination)
        self.currentPage = try container.decodeIfPresent(Int.self, forKey: .currentPage)
            ?? pagination?.page
            ?? 1
        self.lastPage = try container.decodeIfPresent(Int.self, forKey: .lastPage)
            ?? pagination?.pages
            ?? 1
        self.totalBooks = try container.decodeIfPresent(Int.self, forKey: .totalBooks)
            ?? container.decodeIfPresent(Int.self, forKey: .total)
            ?? pagination?.total
            ?? self.books.count
    }

    private enum CodingKeys: String, CodingKey {
        case books
        case items
        case currentPage
        case lastPage
        case totalBooks
        case total
        case pagination
    }
}

private struct BooksPaginationDTO: Decodable, Equatable, Sendable {
    let page: Int?
    let pages: Int?
    let total: Int?
}

public struct LibraryItemDTO: Decodable, Equatable, Sendable {
    public let bookId: String
    public let shelfState: String
    public let progressPercent: Int
    public let lastReadPage: Int
    public let lastReadAt: Int
    public let positionType: String
    public let isDownloaded: Bool
    public let isFavorite: Bool
    public let title: String
    public let author: String
    public let coverUrl: String
    public let pageCount: Int

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.bookId = try container.decodeFlexibleString(forKey: .bookId, fallbackKeys: [.id, .threadId])
        self.shelfState = try container.decodeIfPresent(String.self, forKey: .shelfState) ?? ""
        self.progressPercent = container.decodeFlexibleInt(forKey: .progressPercent)
        self.lastReadPage = container.decodeFlexibleInt(forKey: .lastReadPage)
        self.lastReadAt = container.decodeFlexibleInt(forKey: .lastReadAt, fallbackKeys: [.lastReadDate, .updatedAt])
        self.positionType = try container.decodeIfPresent(String.self, forKey: .positionType) ?? "pdf"
        self.isDownloaded = container.decodeFlexibleBool(forKey: .isDownloaded)
        self.isFavorite = container.decodeFlexibleBool(forKey: .isFavorite)
        self.title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        self.author = try container.decodeIfPresent(String.self, forKey: .author) ?? ""
        self.coverUrl = try container.decodeIfPresent(String.self, forKey: .coverUrl) ?? ""
        self.pageCount = container.decodeFlexibleInt(forKey: .pageCount)
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case bookId
        case threadId
        case shelfState
        case progressPercent
        case lastReadPage
        case lastReadAt
        case lastReadDate
        case positionType
        case updatedAt
        case isDownloaded
        case isFavorite
        case title
        case author
        case coverUrl
        case pageCount
    }

    public init(
        bookId: String,
        shelfState: String,
        progressPercent: Int,
        lastReadPage: Int,
        isDownloaded: Bool,
        isFavorite: Bool,
        title: String,
        author: String,
        coverUrl: String,
        pageCount: Int,
        lastReadAt: Int = 0,
        positionType: String = "pdf"
    ) {
        self.bookId = bookId
        self.shelfState = shelfState
        self.progressPercent = progressPercent
        self.lastReadPage = lastReadPage
        self.lastReadAt = lastReadAt
        self.positionType = positionType
        self.isDownloaded = isDownloaded
        self.isFavorite = isFavorite
        self.title = title
        self.author = author
        self.coverUrl = coverUrl
        self.pageCount = pageCount
    }

    public func updating(
        shelfState: String? = nil,
        progressPercent: Int? = nil,
        lastReadPage: Int? = nil,
        isDownloaded: Bool? = nil,
        isFavorite: Bool? = nil,
        lastReadAt: Int? = nil,
        positionType: String? = nil
    ) -> LibraryItemDTO {
        LibraryItemDTO(
            bookId: bookId,
            shelfState: shelfState ?? self.shelfState,
            progressPercent: progressPercent ?? self.progressPercent,
            lastReadPage: lastReadPage ?? self.lastReadPage,
            isDownloaded: isDownloaded ?? self.isDownloaded,
            isFavorite: isFavorite ?? self.isFavorite,
            title: title,
            author: author,
            coverUrl: coverUrl,
            pageCount: pageCount,
            lastReadAt: lastReadAt ?? self.lastReadAt,
            positionType: positionType ?? self.positionType
        )
    }
}

public extension LibraryItemDTO {
    var normalizedShelfState: String {
        shelfState.trimmingCharacters(in: .whitespacesAndNewlines).uppercased()
    }

    var isOnReadingShelf: Bool {
        switch normalizedShelfState {
        case "OKUYORUM", "READING", "CURRENTLY_READING", "CURRENT":
            return true
        default:
            return progressPercent > 0 && progressPercent < 100
        }
    }

    var isOnWantToReadShelf: Bool {
        normalizedShelfState == "OKUYACAGIM" || normalizedShelfState == "WANT_TO_READ"
    }

    var isOnFinishedShelf: Bool {
        normalizedShelfState == "OKUDUM" || normalizedShelfState == "READ" || normalizedShelfState == "FINISHED" || progressPercent >= 100
    }

    var isFavoriteItem: Bool {
        isFavorite || normalizedShelfState == "FAVORI" || normalizedShelfState == "FAVORITE" || normalizedShelfState == "FAV"
    }

    /// Home/profile "continue reading" should follow the most recently opened unfinished book.
    var isContinueReadingCandidate: Bool {
        if isOnFinishedShelf { return false }
        return isOnReadingShelf || progressPercent > 0 || lastReadPage > 0 || (positionType == "epub" && lastReadAt > 0)
    }

    /// A fetched library is authoritative. Pending writes are overlaid separately by the sync service.
    static func mergingRecency(server: [LibraryItemDTO], local: [LibraryItemDTO]) -> [LibraryItemDTO] {
        server
    }

    /// Values Android sends when changing shelf/favorite without resetting reader progress.
    var readingProgressForShelfUpdate: (percent: Int, page: Int) {
        (progressPercent, lastReadPage)
    }

    /// Display progress: prefer API percent, else derive from lastReadPage/pageCount like Android.
    var displayProgressPercent: Int {
        // Android `libraryProgress`: finished shelf always shows 100%.
        if isOnFinishedShelf { return 100 }
        if progressPercent > 0 { return min(100, max(0, progressPercent)) }
        guard pageCount > 0, lastReadPage > 1 else { return 0 }
        return min(99, max(1, (lastReadPage * 100) / pageCount))
    }

    /// Shelf-aware subtitle for library cards (Android `libraryMetaText`).
    var libraryMetaText: String {
        libraryMetaText(treatingAsDownloaded: isDownloaded)
    }

    func libraryMetaText(treatingAsDownloaded downloaded: Bool) -> String {
        if isOnFinishedShelf { return L10n.libraryMetaFinished }
        if progressPercent > 0 || lastReadPage > 1 {
            if positionType == "epub" { return L10n.commonPercent(displayProgressPercent) }
            return L10n.libraryMetaLastPage(max(1, lastReadPage))
        }
        if downloaded || isDownloaded { return L10n.libraryMetaDownloaded }
        if isOnWantToReadShelf { return L10n.libraryMetaWantToRead }
        if isFavoriteItem { return L10n.libraryMetaFavorite }
        return L10n.libraryMetaContinue
    }

    /// Reading/want/finished label for shelf menus when the API stores FAVORI/NONE without explicit shelf codes.
    var displayShelfStateForMenu: String {
        switch normalizedShelfState {
        case "OKUYORUM", "READING", "CURRENTLY_READING", "CURRENT":
            return "OKUYORUM"
        case "OKUYACAGIM", "WANT_TO_READ":
            return "OKUYACAGIM"
        case "OKUDUM", "READ", "FINISHED":
            return "OKUDUM"
        case "FAVORI", "FAVORITE", "FAV", "NONE", "":
            if isOnReadingShelf { return "OKUYORUM" }
            if isOnWantToReadShelf { return "OKUYACAGIM" }
            if isOnFinishedShelf { return "OKUDUM" }
            return ""
        default:
            return shelfState
        }
    }
}

public extension Array where Element == LibraryItemDTO {
    /// Prefer the newest `lastReadAt`, then the server's original order. Never pick by progress percent.
    func continueReadingItem() -> LibraryItemDTO? {
        let candidates = filter(\.isContinueReadingCandidate)
        guard !candidates.isEmpty else { return nil }
        if let newest = candidates.filter({ $0.lastReadAt > 0 }).max(by: { $0.lastReadAt < $1.lastReadAt }) {
            return newest
        }
        return candidates.first
    }
}

public struct ReaderAccessDTO: Decodable, Equatable, Sendable {
    public let userTier: String
    public let canReadOnline: Bool
    public let canDownload: Bool
    public let denialCode: String?
    public let denialMessage: String?
    public let dailyRead: DailyQuotaDTO?
    public let dailyDownload: DailyQuotaDTO?
}

public extension ReaderAccessDTO {
    var isDailyReadLimitDenied: Bool {
        let code = denialCode?.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() ?? ""
        if code == "DAILY_READ_LIMIT" { return true }
        return dailyRead.map { !$0.isAllowed && $0.limit > 0 } ?? false
    }
}

public struct DailyQuotaDTO: Decodable, Equatable, Sendable {
    public let limit: Int
    public let used: Int
    public let remaining: Int
    public let isUnlimited: Bool
    public let isAllowed: Bool
    public let usagePercent: Int?
}

public struct ReaderSessionDTO: Decodable, Equatable, Sendable {
    public let token: String
    public let sourceUrl: String
    public let fileType: String
    public let apiSourceUrl: String?

    public init(token: String, sourceUrl: String, fileType: String, apiSourceUrl: String? = nil) {
        self.token = token
        self.sourceUrl = sourceUrl
        self.fileType = fileType
        self.apiSourceUrl = apiSourceUrl
    }
}

public struct AuthResponseDTO: Decodable, Equatable, Sendable {
    public let accessToken: String
    public let refreshToken: String?
    public let user: UserProfileDTO
}

public struct EmailChangeResponseDTO: Decodable, Equatable, Sendable {
    public let success: Bool
    public let email: String
    public let confirmationRequired: Bool
}

public struct UserProfileDTO: Decodable, Equatable, Sendable {
    public let userId: String?
    public let username: String
    public let email: String
    public let isPremium: Bool
    public let premiumPlanName: String

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let id = try container.decodeFlexibleString(forKey: .userId, fallbackKeys: [.id])
        self.userId = id.isEmpty || id == "0" ? nil : id
        self.username = try container.decode(String.self, forKey: .username)
        self.email = try container.decode(String.self, forKey: .email)
        self.isPremium = try container.decode(Bool.self, forKey: .isPremium)
        self.premiumPlanName = try container.decode(String.self, forKey: .premiumPlanName)
    }

    private enum CodingKeys: String, CodingKey {
        case userId, id, username, email, isPremium, premiumPlanName
    }
}

public struct ForumDTO: Decodable, Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let description: String
    public let url: String
    public let stats: String?
    public let threadCount: Int?
    public let isBookForum: Bool?

    public init(
        id: String,
        title: String,
        description: String = "",
        url: String = "",
        stats: String? = nil,
        threadCount: Int? = nil,
        isBookForum: Bool? = nil
    ) {
        self.id = id
        self.title = title
        self.description = description
        self.url = url
        self.stats = stats
        self.threadCount = threadCount
        self.isBookForum = isBookForum
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeFlexibleString(forKey: .id, fallbackKeys: [.nodeId])
        self.title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        self.description = try container.decodeIfPresent(String.self, forKey: .description) ?? ""
        self.url = try container.decodeIfPresent(String.self, forKey: .url) ?? ""
        self.stats = try container.decodeIfPresent(String.self, forKey: .stats)
        self.threadCount = try container.decodeIfPresent(Int.self, forKey: .threadCount)
        self.isBookForum = try container.decodeIfPresent(Bool.self, forKey: .isBookForum)
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case nodeId
        case title
        case description
        case url
        case stats
        case threadCount
        case isBookForum
    }
}

public struct ForumThreadDTO: Decodable, Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let username: String
    public let replyCount: Int
    public let viewCount: Int
    public let postDate: Int
    public let canReply: Bool
    public let isSticky: Bool
    public let discussionType: String?
    public let userId: Int?
    public let firstPostId: Int?

    public init(
        id: String,
        title: String,
        username: String,
        replyCount: Int = 0,
        viewCount: Int = 0,
        postDate: Int = 0,
        canReply: Bool = false,
        isSticky: Bool = false,
        discussionType: String? = nil,
        userId: Int? = nil,
        firstPostId: Int? = nil
    ) {
        self.id = id
        self.title = title
        self.username = username
        self.replyCount = replyCount
        self.viewCount = viewCount
        self.postDate = postDate
        self.canReply = canReply
        self.isSticky = isSticky
        self.discussionType = discussionType
        self.userId = userId
        self.firstPostId = firstPostId
    }
}

public struct ForumPostDTO: Decodable, Equatable, Identifiable, Sendable {
    public let id: String
    public let threadId: String
    public let username: String
    public let message: String
    public let postDate: Int
    public let canEdit: Bool
    public let canDelete: Bool
    public let canReply: Bool
    public let threadTitle: String?
    public let imageUrls: [String]?
    public let userId: Int?
    public let avatarUrl: String?
    public let isAdmin: Bool?
    public let isModerator: Bool?
    public let isPremium: Bool?

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeFlexibleString(forKey: .id, fallbackKeys: [.postId])
        self.threadId = try container.decodeFlexibleString(forKey: .threadId)
        self.username = try container.decodeIfPresent(String.self, forKey: .username) ?? ""
        self.message = try container.decodeIfPresent(String.self, forKey: .message) ?? ""
        self.postDate = try container.decodeIfPresent(Int.self, forKey: .postDate) ?? 0
        self.canEdit = container.decodeFlexibleBool(forKey: .canEdit)
        self.canDelete = container.decodeFlexibleBool(forKey: .canDelete)
        self.canReply = container.decodeFlexibleBool(forKey: .canReply)
        self.threadTitle = try container.decodeIfPresent(String.self, forKey: .threadTitle)
        self.imageUrls = try container.decodeIfPresent([String].self, forKey: .imageUrls)
        self.userId = try container.decodeIfPresent(Int.self, forKey: .userId)
        self.avatarUrl = try container.decodeIfPresent(String.self, forKey: .avatarUrl)
        self.isAdmin = try container.decodeIfPresent(Bool.self, forKey: .isAdmin)
        self.isModerator = try container.decodeIfPresent(Bool.self, forKey: .isModerator)
        self.isPremium = try container.decodeIfPresent(Bool.self, forKey: .isPremium)
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case postId
        case threadId
        case username
        case message
        case postDate
        case canEdit
        case canDelete
        case canReply
        case threadTitle
        case imageUrls
        case userId
        case avatarUrl
        case isAdmin
        case isModerator
        case isPremium
    }
}

public struct ProfileBadgeDTO: Decodable, Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let description: String
    public let points: Int
    public let awardDate: Int

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeFlexibleString(forKey: .id)
        self.title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
        self.description = try container.decodeIfPresent(String.self, forKey: .description) ?? ""
        self.points = container.decodeFlexibleInt(forKey: .points)
        self.awardDate = container.decodeFlexibleInt(forKey: .awardDate)
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case title
        case description
        case points
        case awardDate
    }
}

public struct ProfileDTO: Decodable, Equatable, Sendable {
    public let id: String
    public let username: String
    public let email: String
    public let title: String?
    public let userTitle: String?
    public let customTitle: String?
    public let avatarUrl: String?
    public let bannerUrl: String?
    public let messageCount: Int?
    public let reactionScore: Int?
    public let trophyPoints: Int?
    public let registerDate: Int?
    public let lastActivity: Int?
    public let isOnline: Bool?
    public let isStaff: Bool?
    public let canEdit: Bool?
    public let canUploadAvatar: Bool?
    public let canUploadBanner: Bool?
    public let about: String?
    public let signature: String?
    public let location: String?
    public let website: String?
    public let timezone: String?
    public let activityVisible: Bool?
    public let role: UserRoleDTO?
    public let readingStats: ReadingStatsDTO?
    public let badges: [ProfileBadgeDTO]

    public var isAdmin: Bool { role?.isAdmin ?? false }
    public var isModerator: Bool { role?.isModerator ?? false }
    public var isPremium: Bool { role?.isPremium ?? false }
    public var isVipSupporter: Bool { role?.isVipSupporter ?? false }

    /// The display title shown under the username, preferring the member's own custom title.
    public var displayTitle: String? {
        for candidate in [customTitle, title, userTitle, role?.roleLabel] {
            if let candidate, !candidate.isEmpty { return candidate }
        }
        return nil
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeFlexibleString(forKey: .id, fallbackKeys: [.userId])
        self.username = try container.decodeIfPresent(String.self, forKey: .username) ?? ""
        self.email = try container.decodeIfPresent(String.self, forKey: .email) ?? ""
        self.title = try container.decodeIfPresent(String.self, forKey: .title)
        self.userTitle = try container.decodeIfPresent(String.self, forKey: .userTitle)
        self.customTitle = try container.decodeIfPresent(String.self, forKey: .customTitle)
        self.avatarUrl = try container.decodeIfPresent(String.self, forKey: .avatarUrl)
        self.bannerUrl = try container.decodeIfPresent(String.self, forKey: .bannerUrl)
        self.messageCount = try container.decodeIfPresent(Int.self, forKey: .messageCount)
        self.reactionScore = try container.decodeIfPresent(Int.self, forKey: .reactionScore)
        self.trophyPoints = try container.decodeIfPresent(Int.self, forKey: .trophyPoints)
        self.registerDate = try container.decodeIfPresent(Int.self, forKey: .registerDate)
        self.lastActivity = try container.decodeIfPresent(Int.self, forKey: .lastActivity)
        self.isOnline = try container.decodeIfPresent(Bool.self, forKey: .isOnline)
        self.isStaff = try container.decodeIfPresent(Bool.self, forKey: .isStaff)
        self.canEdit = try container.decodeIfPresent(Bool.self, forKey: .canEdit)
        self.canUploadAvatar = try container.decodeIfPresent(Bool.self, forKey: .canUploadAvatar)
        self.canUploadBanner = try container.decodeIfPresent(Bool.self, forKey: .canUploadBanner)
        self.about = try container.decodeIfPresent(String.self, forKey: .about)
        self.signature = try container.decodeIfPresent(String.self, forKey: .signature)
        self.location = try container.decodeIfPresent(String.self, forKey: .location)
        self.website = try container.decodeIfPresent(String.self, forKey: .website)
        self.timezone = try container.decodeIfPresent(String.self, forKey: .timezone)
        self.activityVisible = try container.decodeIfPresent(Bool.self, forKey: .activityVisible)
        self.role = try container.decodeIfPresent(UserRoleDTO.self, forKey: .role)
        self.readingStats = try container.decodeIfPresent(ReadingStatsDTO.self, forKey: .readingStats)
        self.badges = try container.decodeIfPresent([ProfileBadgeDTO].self, forKey: .badges)
            ?? container.decodeIfPresent([ProfileBadgeDTO].self, forKey: .earnedBadges)
            ?? []
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case userId
        case username
        case email
        case title
        case userTitle
        case customTitle
        case avatarUrl
        case bannerUrl
        case messageCount
        case reactionScore
        case trophyPoints
        case registerDate
        case lastActivity
        case isOnline
        case isStaff
        case canEdit
        case canUploadAvatar
        case canUploadBanner
        case about
        case signature
        case location
        case website
        case timezone
        case activityVisible
        case role
        case readingStats
        case badges
        case earnedBadges
    }
}

public struct PresenceTouchDTO: Decodable, Equatable, Sendable {
    public let success: Bool
}

public struct MemberVisitDTO: Decodable, Equatable, Sendable {
    public let success: Bool
    public let recorded: Bool?
}

public struct NotificationDTO: Decodable, Equatable, Identifiable, Sendable {
    public let id: String
    public let type: String
    public let title: String
    public let message: String
    public let actorUsername: String?
    public let actorUserId: Int?
    public let targetUrl: String?
    public let appRoute: String?
    public let contentId: Int?
    public let action: String?
    public let eventDate: Int?
    public let isRead: Bool?
    public let isViewed: Bool?

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeFlexibleString(forKey: .id, fallbackKeys: [.alertId])
        self.type = try container.decodeFlexibleString(forKey: .type, fallbackKeys: [.contentType])
        self.title = try container.decodeIfPresent(String.self, forKey: .title) ?? "Bildirim"
        self.message = try container.decodeIfPresent(String.self, forKey: .message) ?? ""
        self.actorUsername = try container.decodeIfPresent(String.self, forKey: .actorUsername)
        let actor = container.decodeFlexibleInt(forKey: .actorUserId, fallbackKeys: [.userId])
        self.actorUserId = actor > 0 ? actor : nil
        self.targetUrl = try container.decodeIfPresent(String.self, forKey: .targetUrl)
        let route = try container.decodeIfPresent(String.self, forKey: .appRoute)
        self.appRoute = route?.isEmpty == false ? route : nil
        let content = container.decodeFlexibleInt(forKey: .contentId)
        self.contentId = content > 0 ? content : nil
        let action = try container.decodeIfPresent(String.self, forKey: .action)
        self.action = action?.isEmpty == false ? action : nil
        let eventDate = container.decodeFlexibleInt(forKey: .eventDate)
        self.eventDate = eventDate > 0 ? eventDate : nil
        if container.contains(.isRead) {
            self.isRead = container.decodeFlexibleBool(forKey: .isRead)
        } else {
            self.isRead = container.decodeFlexibleInt(forKey: .readDate) > 0 ? true : nil
        }
        if container.contains(.isViewed) {
            self.isViewed = container.decodeFlexibleBool(forKey: .isViewed)
        } else {
            self.isViewed = container.decodeFlexibleInt(forKey: .viewDate) > 0 ? true : nil
        }
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case alertId
        case type
        case contentType
        case title
        case message
        case actorUsername
        case actorUserId
        case userId
        case targetUrl
        case appRoute
        case contentId
        case action
        case eventDate
        case isRead
        case isViewed
        case readDate
        case viewDate
    }
}

public struct NotificationCountsDTO: Decodable, Equatable, Sendable {
    public let unread: Int
    public let unviewed: Int?
    public let conversationsUnread: Int?

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.unread = container.decodeFlexibleInt(forKey: .unread)
        self.unviewed = container.contains(.unviewed) ? container.decodeFlexibleInt(forKey: .unviewed) : nil
        self.conversationsUnread = container.contains(.conversationsUnread)
            ? container.decodeFlexibleInt(forKey: .conversationsUnread)
            : nil
    }

    private enum CodingKeys: String, CodingKey {
        case unread
        case unviewed
        case conversationsUnread
    }
}

extension KeyedDecodingContainer {
    func decodeFlexibleStringIfPresent(forKey key: Key) throws -> String? {
        if let value = try? decodeIfPresent(String.self, forKey: key) {
            return value
        }
        if let intValue = try? decodeIfPresent(Int.self, forKey: key) {
            return String(intValue)
        }
        return nil
    }

    func decodeFlexibleString(forKey key: Key, fallbackKeys: [Key] = []) throws -> String {
        for candidate in [key] + fallbackKeys {
            if let value = try? decodeIfPresent(String.self, forKey: candidate) {
                return value
            }
            if let intValue = try? decodeIfPresent(Int.self, forKey: candidate) {
                return String(intValue)
            }
        }
        return ""
    }

    /// The mobile API returns some numeric fields as strings (for example `page_number: ""`).
    func decodeFlexibleInt(forKey key: Key, fallbackKeys: [Key] = [], default defaultValue: Int = 0) -> Int {
        for candidate in [key] + fallbackKeys {
            if let value = try? decodeIfPresent(Int.self, forKey: candidate) {
                return value
            }
            if let text = try? decodeIfPresent(String.self, forKey: candidate), let value = Int(text) {
                return value
            }
            if let value = try? decodeIfPresent(Double.self, forKey: candidate) {
                return Int(value)
            }
        }
        return defaultValue
    }

    func decodeFlexibleBool(forKey key: Key, default defaultValue: Bool = false) -> Bool {
        if let value = try? decodeIfPresent(Bool.self, forKey: key) {
            return value
        }
        if let value = try? decodeIfPresent(Int.self, forKey: key) {
            return value != 0
        }
        if let text = try? decodeIfPresent(String.self, forKey: key) {
            return text == "1" || text.lowercased() == "true"
        }
        return defaultValue
    }
}
