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
