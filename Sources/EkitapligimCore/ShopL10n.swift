import Foundation

public enum ShopL10n {
    public static func text(_ key: String) -> String {
        NSLocalizedString(key, tableName: "Shop", bundle: .module, comment: "Reader shop")
    }

    public static func text(_ key: String, _ values: String...) -> String {
        String(format: text(key), arguments: values.map { $0 as NSString })
    }

    /// Jeton amounts are written with the site's own thousands separator.
    public static func coins(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.locale = Locale(identifier: "tr_TR")
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: value)) ?? String(value)
    }

    public static func rating(_ value: Double) -> String {
        String(format: "%.1f", locale: Locale(identifier: "tr_TR"), value)
    }
}
