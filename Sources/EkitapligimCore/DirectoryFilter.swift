import Foundation

/// The API's q parameter is a contains search. Initial-letter matching stays explicit
/// so names containing a letter elsewhere cannot be mistaken for that letter's index.
public struct DirectoryFilter: Hashable, Sendable {
    public static let letters = ["#", "A", "B", "C", "Ç", "D", "E", "F", "G", "Ğ", "H", "I", "İ", "J", "K", "L", "M", "N", "O", "Ö", "P", "R", "S", "Ş", "T", "U", "Ü", "V", "Y", "Z"]
    private static let locale = Locale(identifier: "tr_TR")
    public let query: String
    public let letter: String

    public init(query: String = "", letter: String = "#") {
        self.query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = letter.trimmingCharacters(in: .whitespacesAndNewlines).uppercased(with: Self.locale)
        self.letter = Self.letters.contains(normalized) ? normalized : "#"
    }

    public var isUnfiltered: Bool { query.isEmpty && letter == "#" }
    public var remoteQuery: String? {
        // The directory API only accepts a literal substring. Match the remaining words locally.
        guard !query.isEmpty else { return letter == "#" ? nil : letter }
        let tokens: [Substring] = query.split(whereSeparator: \.isWhitespace)
        return tokens.max(by: { $0.count < $1.count }).map { String($0) }
    }

    public func matches(_ item: DirectoryItemDTO) -> Bool {
        let name = item.name.trimmingCharacters(in: .whitespacesAndNewlines)
        let initial = name.first.map { String($0).uppercased(with: Self.locale) }
        guard letter == "#" || initial == letter else { return false }
        if query.isEmpty { return true }
        let folded = CatalogSearchText.fold(name)
        let words = CatalogSearchText.fold(query).split { !$0.isLetter && !$0.isNumber }
        return !words.isEmpty && words.allSatisfy { folded.contains(String($0)) }
    }

    public func sorted(_ items: [DirectoryItemDTO], ascending: Bool) -> [DirectoryItemDTO] {
        items.sorted {
            let order = $0.name.compare($1.name, options: .caseInsensitive, locale: Self.locale)
            if order == .orderedSame { return $0.id < $1.id }
            return order == (ascending ? .orderedAscending : .orderedDescending)
        }
    }
}
