import Foundation

public enum ActivityFeedGroup: String, CaseIterable, Sendable {
    case all, print, audio, requests, community

    public func matches(_ item: LiveActivityItemDTO, query: String) -> Bool {
        guard self == .all || self == item.feedGroup else { return false }
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return term.isEmpty || [item.message, item.actor?.username, item.book?.title, item.book?.author]
            .contains { $0?.localizedStandardContains(term) == true }
    }
}

extension LiveActivityItemDTO {
    public var feedGroup: ActivityFeedGroup {
        if !(audioBookId ?? "").trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || type.hasPrefix("audio_") {
            return .audio
        }
        if (Int(requestId ?? "") ?? 0) > 0 || type.contains("request") { return .requests }
        if book != nil && !type.hasPrefix("social_") { return .print }
        return .community
    }
}
