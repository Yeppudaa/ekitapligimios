import Foundation

/// Editorial metadata only. Navigation still resolves the book by ID through the catalog.
public struct WinterPick: Decodable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let author: String
    public let coverURL: String

    public static let selection: [WinterPick] = {
        guard let url = Bundle.module.url(forResource: "WinterSelection", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let books = try? JSONDecoder().decode([WinterPick].self, from: data) else { return [] }
        return books
    }()
}

public enum WinterL10n {
    public static func text(_ key: String) -> String {
        NSLocalizedString(key, tableName: "Winter", bundle: .module, comment: "New Year appearance")
    }

    public static func count(_ key: String, _ value: Int) -> String {
        String(format: text(key), locale: Locale.current, value)
    }
}

/// Android’s 2027 editorial order. The directory detail still uses the live slug.
public struct WinterDirectoryPick: Decodable, Sendable, Identifiable {
    public let item: DirectoryItemDTO
    public let images: [String]
    public var id: String { item.kind + "." + item.slug }
    private static let picks: [Self] = {
        guard let url = Bundle.module.url(forResource: "DirectoryPicks", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let items = try? JSONDecoder().decode([Self].self, from: data) else { return [] }
        return items
    }()
    public static func entries(_ kind: DirectoryKind) -> [Self] { picks.filter { $0.item.kind == kind.rawValue } }
}
