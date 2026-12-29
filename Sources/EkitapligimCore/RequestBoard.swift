import Foundation

public enum RequestBoardOrder: Int, CaseIterable, Sendable {
    case featured, newest, votes

    public func entries(_ items: [BookRequestDTO], status: String, query: String) -> [BookRequestDTO] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return items.filter { item in
            (status.isEmpty || item.status.uppercased() == status)
            && (term.isEmpty || item.title.localizedStandardContains(term)
                || item.author.localizedStandardContains(term) || item.isbn.contains(term))
        }.sorted { lhs, rhs in
            if self == .featured && lhs.allowsVote != rhs.allowsVote { return lhs.allowsVote }
            if self != .newest && lhs.voteCount != rhs.voteCount { return lhs.voteCount > rhs.voteCount }
            if lhs.createdAt != rhs.createdAt { return lhs.createdAt > rhs.createdAt }
            return (Int64(lhs.id) ?? 0) > (Int64(rhs.id) ?? 0)
        }
    }
}
