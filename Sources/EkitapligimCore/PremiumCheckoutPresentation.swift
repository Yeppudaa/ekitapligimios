import Foundation

/// Plan selection, order summary and purchase status texts. They mirror the Android checkout;
/// these cover the App Store method; card payments use `IyzicoCheckoutPolicy`.
public enum PremiumCheckoutPresentation {
    /// Android preselects the yearly plan; fall back to the first available product.
    public static func defaultSelection(in productIDs: [String]) -> String? {
        productIDs.first { PremiumProductCatalog.subscriptionMonths(for: $0) == 12 } ?? productIDs.first
    }

    /// Keeps a valid selection while the loaded product list changes.
    public static func resolvedSelection(_ selected: String?, in productIDs: [String]) -> String? {
        if let selected, productIDs.contains(selected) { return selected }
        return defaultSelection(in: productIDs)
    }

    public static func selectedPackage(_ name: String) -> String {
        String(format: PremiumDesignL10n.text("checkout.selectedPackage"), name)
    }

    public static func payTitle(price: String) -> String {
        String(format: PremiumDesignL10n.text("checkout.pay"), price)
    }

    public static func isRecurring(_ productID: String) -> Bool {
        PremiumProductCatalog.subscriptionMonths(for: productID) != nil
    }

    /// Shown beside the pay button, as App Review expects for auto-renewable plans.
    public static func billingNote(for productID: String) -> String {
        PremiumDesignL10n.text(isRecurring(productID) ? "checkout.renews" : "checkout.oneTime")
    }

    public static func status(for state: PurchaseState) -> PremiumPurchaseStatus? {
        switch state {
        case .purchasing:
            return PremiumPurchaseStatus(tone: .progress,
                                         title: PremiumDesignL10n.text("status.verifying.title"),
                                         detail: PremiumDesignL10n.text("status.verifying.detail"))
        case .pending:
            return PremiumPurchaseStatus(tone: .progress,
                                         title: PremiumDesignL10n.text("status.pending.title"),
                                         detail: PremiumDesignL10n.text("status.pending.detail"))
        case .purchased(let productID, _):
            return PremiumPurchaseStatus(tone: .success,
                                         title: PremiumDesignL10n.text("status.paid.title"),
                                         detail: PremiumDesignL10n.text(productID == PremiumProductCatalog.vipID
                                                                        ? "status.paid.vip" : "status.paid.detail"))
        case .restored:
            return PremiumPurchaseStatus(tone: .success,
                                         title: PremiumDesignL10n.text("status.restored.title"),
                                         detail: PremiumDesignL10n.text("status.restored.detail"))
        case .failed(let message):
            return PremiumPurchaseStatus(tone: .failure,
                                         title: PremiumDesignL10n.text("status.failed.title"),
                                         detail: message)
        case .notLoaded, .loading, .available:
            return nil
        }
    }
}

public struct PremiumPurchaseStatus: Equatable, Sendable {
    public enum Tone: Equatable, Sendable { case progress, success, failure }

    public let tone: Tone
    public let title: String
    public let detail: String

    public init(tone: Tone, title: String, detail: String) {
        self.tone = tone
        self.title = title
        self.detail = detail
    }
}
