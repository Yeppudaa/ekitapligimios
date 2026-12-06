import Foundation

/// One Premium plan offered with two payment methods: card (iyzico, the website's prices) and
/// App Store (StoreKit, unchanged). Either side may be missing when its store is unavailable.
public struct PremiumOffer: Equatable, Sendable, Identifiable {
    public let code: String
    public let card: IyzicoPlan?
    public let appStore: StoreProduct?

    public var id: String { code }

    public init(code: String, card: IyzicoPlan?, appStore: StoreProduct?) {
        self.code = code
        self.card = card
        self.appStore = appStore
    }

    public var name: String { card?.displayTitle ?? appStore?.displayName ?? "" }
    public var isYearly: Bool { code == "yillik" }
    /// The website price leads; the App Store price is shown on its own button.
    public var price: String {
        if let card { return IyzicoCheckoutPolicy.lira(card.amountMinor) }
        return appStore?.displayPrice ?? ""
    }
    public var isActiveOnWebsite: Bool { card?.active == true }
    /// Daily download allowance shown on the plan card, as on Android.
    public var dailyDownloads: Int? {
        ["aylik": 10, "ucaylik": 15, "altiaylik": 20, "yillik": 25, "vip": 30][code]
    }

    /// Display order and the matching StoreKit product for each website plan code.
    public static let appStoreProducts: [(code: String, productID: String)] = [
        ("aylik", "com.ekitapligim.app.premium.monthly"),
        ("ucaylik", "com.ekitapligim.app.premium.quarterly"),
        ("altiaylik", "com.ekitapligim.app.premium.semiannual"),
        ("yillik", "com.ekitapligim.app.premium.yearly"),
        ("vip", PremiumProductCatalog.lifetimeID),
        (IyzicoPlan.vipSupporterCode, PremiumProductCatalog.vipID)
    ]

    public static func productID(for code: String) -> String? {
        appStoreProducts.first { $0.code == code }?.productID
    }

    /// Membership plans in website order. VIP Destekçi is offered separately by `vipSupporter`.
    public static func plans(appStore: [StoreProduct], card: IyzicoCatalog?) -> [PremiumOffer] {
        appStoreProducts.filter { $0.code != IyzicoPlan.vipSupporterCode }.compactMap { entry in
            let cardPlan = card?.plans.first { $0.code == entry.code }
            let product = appStore.first { $0.id == entry.productID }
            guard cardPlan != nil || product != nil else { return nil }
            return PremiumOffer(code: entry.code, card: cardPlan, appStore: product)
        }
    }

    public static func vipSupporter(appStore: StoreProduct?, card: IyzicoCatalog?) -> PremiumOffer? {
        let cardPlan = card?.vipSupporterPlan
        guard cardPlan != nil || appStore != nil else { return nil }
        return PremiumOffer(code: IyzicoPlan.vipSupporterCode, card: cardPlan, appStore: appStore)
    }

    /// Android preselects the yearly plan.
    public static func resolvedSelection(_ selected: String?, in offers: [PremiumOffer]) -> String? {
        if let selected, offers.contains(where: { $0.code == selected }) { return selected }
        return offers.first { $0.isYearly }?.code ?? offers.first?.code
    }

    public static func cardTitle(price: String?) -> String {
        guard let price, !price.isEmpty else { return IyzicoL10n.text("method.card") }
        return String(format: IyzicoL10n.text("method.cardPrice"), price)
    }

    public static func appStoreTitle(price: String?) -> String {
        guard let price, !price.isEmpty else { return IyzicoL10n.text("method.appStore") }
        return String(format: IyzicoL10n.text("method.appStorePrice"), price)
    }
}
