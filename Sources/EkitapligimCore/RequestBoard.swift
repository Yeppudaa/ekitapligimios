import Foundation

/// Board totals stay independent of pagination, the search field and the selected status.
public struct RequestBoardCounts: Equatable, Sendable {
    public let total: Int
    public let pending: Int
    public let acquired: Int
    public let rejected: Int
    public let support: Int

    public init(stats: BookRequestStatsDTO?, loadedItems: [BookRequestDTO]) {
        if let stats {
            total = stats.total
            pending = stats.pending
            acquired = stats.acquired
            rejected = stats.rejected
            support = stats.support
            return
        }

        // Older servers only return the list. Count it before applying local filters.
        total = loadedItems.count
        pending = loadedItems.lazy.filter(\.allowsVote).count
        acquired = loadedItems.lazy.filter(\.isAcquired).count
        rejected = loadedItems.lazy.filter { $0.status.uppercased() == "REJECTED" }.count
        support = loadedItems.reduce(0) { $0 + $1.voteCount }
    }

    public func count(for status: String) -> Int {
        switch status {
        case "": total
        case "PENDING": pending
        case "ACQUIRED": acquired
        case "REJECTED": rejected
        default: 0
        }
    }
}

public enum RequestBoardOrder: Int, CaseIterable, Sendable {
    case featured, newest, votes

    public func entries(_ items: [BookRequestDTO], status: String, query: String,
                        promoted: Set<String> = []) -> [BookRequestDTO] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return items.filter { item in
            (status.isEmpty || item.status.uppercased() == status)
            && (term.isEmpty || item.title.localizedStandardContains(term)
                || item.author.localizedStandardContains(term) || item.isbn.contains(term))
        }.sorted { lhs, rhs in
            // Promoted requests keep the first places while their book is pending, like on the website.
            let first = lhs.allowsVote && promoted.contains(lhs.id)
            if first != (rhs.allowsVote && promoted.contains(rhs.id)) { return first }
            if self == .featured && lhs.allowsVote != rhs.allowsVote { return lhs.allowsVote }
            if self != .newest && lhs.voteCount != rhs.voteCount { return lhs.voteCount > rhs.voteCount }
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt > rhs.createdAt }
            return (Int64(lhs.id) ?? 0) > (Int64(rhs.id) ?? 0)
        }
    }
}
