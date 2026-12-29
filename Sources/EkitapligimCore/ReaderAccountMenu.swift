import Foundation

public enum AccountL10n {
    public static func text(_ key: String) -> String {
        NSLocalizedString(key, tableName: "ReaderAccount", bundle: .module, comment: "Reader account")
    }
}

public struct ReaderAccountCard: Identifiable, Sendable {
    public let id: String
    public let icon: String
    public let tile: Int
    public let wash: UInt32
    public let group: Int
    public let optional: Bool

    public static let all: [ReaderAccountCard] = [
        .init(id: "details", icon: "person.crop.circle", tile: 0, wash: 0xFFF3D9, group: 1, optional: false),
        .init(id: "security", icon: "checkmark.shield", tile: 1, wash: 0xE3F5F1, group: 1, optional: false),
        .init(id: "privacy", icon: "lock", tile: 16, wash: 0xE9F1FF, group: 1, optional: false),
        .init(id: "preferences", icon: "slider.horizontal.3", tile: 2, wash: 0xFDF0E7, group: 1, optional: false),
        .init(id: "newsletter", icon: "envelope", tile: 3, wash: 0xFBEBE8, group: 1, optional: true),
        .init(id: "connected", icon: "link", tile: 4, wash: 0xFFF3D9, group: 1, optional: true),
        .init(id: "signature", icon: "pencil", tile: 5, wash: 0xE9F1FF, group: 1, optional: true),
        .init(id: "applications", icon: "square.grid.2x2", tile: 11, wash: 0xFFF3D9, group: 1, optional: true),
        .init(id: "books", icon: "book", tile: 9, wash: 0xE3F5F1, group: 2, optional: true),
        .init(id: "audio", icon: "headphones", tile: 17, wash: 0xFFF3D9, group: 2, optional: true),
        .init(id: "bookmarks", icon: "bookmark", tile: 12, wash: 0xE3F5F1, group: 2, optional: true),
        .init(id: "subscriptions", icon: "creditcard", tile: 15, wash: 0xFFF3D9, group: 2, optional: false),
        .init(id: "premium", icon: "crown", tile: 13, wash: 0xE9F1FF, group: 2, optional: false),
        .init(id: "alerts", icon: "bell", tile: 14, wash: 0xF3EBFA, group: 3, optional: false),
        .init(id: "reactions", icon: "heart", tile: 6, wash: 0xFBEBE8, group: 3, optional: false),
        .init(id: "following", icon: "person.2", tile: 7, wash: 0xE9F1FF, group: 3, optional: false),
        .init(id: "ignored", icon: "hand.raised", tile: 8, wash: 0xEFF6E9, group: 3, optional: false),
        .init(id: "stats", icon: "chart.bar", tile: 11, wash: 0xE3F5F1, group: 3, optional: false),
        .init(id: "messages", icon: "message", tile: 10, wash: 0xE9F1FF, group: 3, optional: false),
        .init(id: "requests", icon: "books.vertical", tile: 12, wash: 0xE3F5F1, group: 3, optional: false),
        .init(id: "comments", icon: "text.bubble", tile: 5, wash: 0xFFF3D9, group: 3, optional: false),
        .init(id: "logout", icon: "rectangle.portrait.and.arrow.right", tile: 16, wash: 0xFBEBE8, group: 1, optional: false)
    ]

    public static func filtered(group: Int, query: String, allowed: Set<String>?, canEdit: Bool) -> [Self] {
        func normalize(_ value: String) -> String {
            value.lowercased(with: Locale(identifier: "tr_TR")).replacingOccurrences(of: "ı", with: "i")
                .folding(options: .diacriticInsensitive, locale: Locale(identifier: "tr_TR"))
        }
        let term = normalize(query.trimmingCharacters(in: .whitespacesAndNewlines))
        return all.filter { item in
            guard (group == 0 || group == item.group), canEdit || item.id != "details",
                  !item.optional || allowed?.contains(item.id) != false else { return false }
            return term.isEmpty || ["title", "desc", "action"].contains { suffix in
                normalize(AccountL10n.text(item.id + "." + suffix)).contains(term)
            }
        }
    }
}
